

package com.mycompany.librarymanagementsystem;

import jakarta.servlet.ServletException;
import jakarta.servlet.annotation.WebServlet;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.util.Base64;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.PBEKeySpec;

@WebServlet("/login")
public class LoginServlet extends HttpServlet {

    private static final String HASH_PREFIX = "pbkdf2$";
    private static final int ITERATIONS = 120000;
    private static final int KEY_LENGTH = 256;
    private static final int SALT_LENGTH = 16;

    private static final SecureRandom RANDOM = new SecureRandom();

    @Override
    protected void doPost(HttpServletRequest request,
                          HttpServletResponse response)
            throws ServletException, IOException {

        request.setCharacterEncoding("UTF-8");
        response.setContentType("text/html;charset=UTF-8");

        String role = request.getParameter("role");
        String username = request.getParameter("username");
        String password = request.getParameter("password");

        if (role == null || username == null || password == null
                || username.trim().isEmpty() || password.isEmpty()) {

            showError(response, "Please enter all login details.");
            return;
        }

        try (Connection con = Database.getConnection()) {

            // ADMIN LOGIN
            if ("admin".equals(role)) {

                String sql =
                    "SELECT username, password FROM admins WHERE username = ?";

                try (PreparedStatement ps = con.prepareStatement(sql)) {

                    ps.setString(1, username.trim());

                    try (ResultSet rs = ps.executeQuery()) {

                        if (rs.next()) {

                            String storedPassword = rs.getString("password");

                            if (verifyPassword(password, storedPassword)) {

                                // Upgrade an existing plain-text password.
                                if (!isHashed(storedPassword)) {

                                    String newHash = hashPassword(password);

                                    try (PreparedStatement updatePs =
                                        con.prepareStatement(
                                            "UPDATE admins SET password = ? WHERE username = ?")) {

                                        updatePs.setString(1, newHash);
                                        updatePs.setString(2, username.trim());
                                        updatePs.executeUpdate();
                                    }
                                }

                                createAdminSession(request, username.trim());

                                response.sendRedirect("dashboard.jsp");

                            } else {
                                showError(response,
                                    "Invalid username or password. Please try again.");
                            }

                        } else {
                            showError(response,
                                "Invalid username or password. Please try again.");
                        }
                    }
                }

            // STUDENT LOGIN
            } else if ("student".equals(role)) {

                String sql =
                    "SELECT student_id, name, usn, password FROM students " +
                    "WHERE usn = ?";

                try (PreparedStatement ps = con.prepareStatement(sql)) {

                    ps.setString(1, username.trim().toUpperCase());

                    try (ResultSet rs = ps.executeQuery()) {

                        if (rs.next()) {

                            String storedPassword = rs.getString("password");

                            if (verifyPassword(password, storedPassword)) {

                                int studentId = rs.getInt("student_id");
                                String studentName = rs.getString("name");
                                String usn = rs.getString("usn");

                                // Upgrade an existing plain-text password.
                                if (!isHashed(storedPassword)) {

                                    String newHash = hashPassword(password);

                                    try (PreparedStatement updatePs =
                                        con.prepareStatement(
                                            "UPDATE students SET password = ? WHERE student_id = ?")) {

                                        updatePs.setString(1, newHash);
                                        updatePs.setInt(2, studentId);
                                        updatePs.executeUpdate();
                                    }
                                }

                                createStudentSession(
                                    request, studentId, studentName, usn);

                                response.sendRedirect("student-dashboard.jsp");

                            } else {
                                showError(response,
                                    "Invalid USN or password. Please try again.");
                            }

                        } else {
                            showError(response,
                                "Invalid USN or password. Please try again.");
                        }
                    }
                }

            } else {
                showError(response, "Please select a valid account type.");
            }

        } catch (Exception e) {

            response.setStatus(HttpServletResponse.SC_INTERNAL_SERVER_ERROR);

            showError(response,
                "Something went wrong. Please try again later.");

            e.printStackTrace(System.err);
        }
    }

    // CREATE ADMIN SESSION
    private void createAdminSession(HttpServletRequest request,
                                    String username) {

        HttpSession oldSession = request.getSession(false);

        if (oldSession != null) {
            oldSession.invalidate();
        }

        HttpSession session = request.getSession(true);

        session.setAttribute("username", username);
        session.setAttribute("role", "admin");
    }

    // CREATE STUDENT SESSION
    private void createStudentSession(HttpServletRequest request,
                                      int studentId,
                                      String studentName,
                                      String usn) {

        HttpSession oldSession = request.getSession(false);

        if (oldSession != null) {
            oldSession.invalidate();
        }

        HttpSession session = request.getSession(true);

        session.setAttribute("role", "student");
        session.setAttribute("studentId", studentId);
        session.setAttribute("studentName", studentName);
        session.setAttribute("usn", usn);
    }

    // CHECK WHETHER PASSWORD IS ALREADY HASHED
    private boolean isHashed(String storedPassword) {
        return storedPassword != null
                && storedPassword.startsWith(HASH_PREFIX);
    }

    // VERIFY PASSWORD
    private boolean verifyPassword(String enteredPassword,
                                   String storedPassword)
            throws GeneralSecurityException {

        if (storedPassword == null) {
            return false;
        }

        // Check an existing PBKDF2 password.
        if (isHashed(storedPassword)) {

            String[] parts = storedPassword.split("\\$");

            if (parts.length != 4) {
                return false;
            }

            try {
                int iterations = Integer.parseInt(parts[1]);

                if (iterations < 10000 || iterations > 1000000) {
                    return false;
                }

                byte[] salt = Base64.getDecoder().decode(parts[2]);
                byte[] expectedHash = Base64.getDecoder().decode(parts[3]);

                if (salt.length != SALT_LENGTH
                        || expectedHash.length != KEY_LENGTH / 8) {
                    return false;
                }

                byte[] actualHash = generateHash(
                    enteredPassword, salt, iterations);

                return MessageDigest.isEqual(expectedHash, actualHash);

            } catch (IllegalArgumentException e) {
                return false;
            }
        }

        // Temporary support for existing plain-text passwords.
        return MessageDigest.isEqual(
            enteredPassword.getBytes(StandardCharsets.UTF_8),
            storedPassword.getBytes(StandardCharsets.UTF_8)
        );
    }

    // GENERATE PBKDF2 HASH
    private String hashPassword(String password)
            throws GeneralSecurityException {

        byte[] salt = new byte[SALT_LENGTH];
        RANDOM.nextBytes(salt);

        byte[] hash = generateHash(password, salt, ITERATIONS);

        return HASH_PREFIX
                + ITERATIONS + "$"
                + Base64.getEncoder().encodeToString(salt) + "$"
                + Base64.getEncoder().encodeToString(hash);
    }

    // GENERATE HASH USING JAVA'S BUILT-IN PBKDF2
    private byte[] generateHash(String password,
                                byte[] salt,
                                int iterations)
            throws GeneralSecurityException {

        PBEKeySpec spec = new PBEKeySpec(
            password.toCharArray(),
            salt,
            iterations,
            KEY_LENGTH
        );

        try {
            SecretKeyFactory factory =
                SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256");

            return factory.generateSecret(spec).getEncoded();

        } finally {
            spec.clearPassword();
        }
    }

    // DISPLAY LOGIN ERROR
    private void showError(HttpServletResponse response, String message)
            throws IOException {

        response.setContentType("text/html;charset=UTF-8");

        response.getWriter().println(
            "<!DOCTYPE html>" +
            "<html>" +
            "<head>" +
            "<title>BookNest | Login</title>" +
            "<meta name='viewport' content='width=device-width, initial-scale=1.0'>" +

            "<style>" +
            "* { box-sizing: border-box; }" +

            "body {" +
            "margin: 0;" +
            "font-family: Arial, sans-serif;" +
            "background: #f5f4ef;" +
            "display: flex;" +
            "justify-content: center;" +
            "align-items: center;" +
            "min-height: 100vh;" +
            "color: #26352d;" +
            "padding: 20px;" +
            "}" +

            ".card {" +
            "background: white;" +
            "width: 100%;" +
            "max-width: 420px;" +
            "padding: 45px 30px;" +
            "border-radius: 14px;" +
            "text-align: center;" +
            "box-shadow: 0 8px 30px rgba(0,0,0,0.07);" +
            "}" +

            ".brand {" +
            "color: #203b30;" +
            "font-size: 18px;" +
            "font-weight: bold;" +
            "letter-spacing: 2px;" +
            "margin-bottom: 30px;" +
            "}" +

            "h1 {" +
            "color: #203b30;" +
            "font-size: 27px;" +
            "margin-bottom: 12px;" +
            "}" +

            "p {" +
            "color: #68746d;" +
            "line-height: 1.6;" +
            "font-size: 14px;" +
            "}" +

            "a {" +
            "display: inline-block;" +
            "margin-top: 22px;" +
            "padding: 13px 28px;" +
            "background: #294d3b;" +
            "color: white;" +
            "text-decoration: none;" +
            "border-radius: 7px;" +
            "}" +

            "a:hover { background: #1c382a; }" +
            "</style>" +

            "</head>" +
            "<body>" +

            "<div class='card'>" +
            "<div class='brand'>BOOKNEST</div>" +
            "<h1>Oops!</h1>" +
            "<p>" + escapeHTML(message) + "</p>" +
            "<a href='login.html'>Back to Login</a>" +
            "</div>" +

            "</body>" +
            "</html>"
        );
    }

    // ESCAPE HTML
    private String escapeHTML(String value) {

        if (value == null) return "";

        return value.replace("&", "&amp;")
                    .replace("<", "&lt;")
                    .replace(">", "&gt;")
                    .replace("\"", "&quot;")
                    .replace("'", "&#39;");
    }
}
