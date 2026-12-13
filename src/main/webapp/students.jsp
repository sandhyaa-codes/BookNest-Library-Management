
<%@ page import="java.sql.*" %>
<%@ page import="com.mycompany.librarymanagementsystem.Database" %>
<%@ page import="java.security.GeneralSecurityException" %>
<%@ page import="java.security.SecureRandom" %>
<%@ page import="java.util.Base64" %>
<%@ page import="javax.crypto.SecretKeyFactory" %>
<%@ page import="javax.crypto.spec.PBEKeySpec" %>

<%!
    private static final int ITERATIONS = 120000;
    private static final int KEY_LENGTH = 256;
    private static final int SALT_LENGTH = 16;
    private static final SecureRandom RANDOM = new SecureRandom();

    public String escapeHTML(String value) {
        if (value == null) return "";

        return value.replace("&", "&amp;")
                    .replace("<", "&lt;")
                    .replace(">", "&gt;")
                    .replace("\"", "&quot;")
                    .replace("'", "&#39;");
    }

    public String hashPassword(String password)
            throws GeneralSecurityException {

        byte[] salt = new byte[SALT_LENGTH];
        RANDOM.nextBytes(salt);

        PBEKeySpec spec = new PBEKeySpec(
            password.toCharArray(), salt, ITERATIONS, KEY_LENGTH
        );

        try {
            SecretKeyFactory factory =
                SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256");

            byte[] hash = factory.generateSecret(spec).getEncoded();

            return "pbkdf2$" + ITERATIONS + "$"
                + Base64.getEncoder().encodeToString(salt) + "$"
                + Base64.getEncoder().encodeToString(hash);

        } finally {
            spec.clearPassword();
        }
    }
%>

<%
    if (!"admin".equals(session.getAttribute("role"))) {
        response.sendRedirect("login.html");
        return;
    }

    String message = "";
    String error = "";

    int editId = 0;

    if (request.getParameter("edit") != null) {
        try {
            editId = Integer.parseInt(request.getParameter("edit"));
        } catch (NumberFormatException e) {
            editId = 0;
        }
    }

    String editName = "";
    String editUsn = "";
    String editDepartment = "";
    String editEmail = "";

    if ("POST".equalsIgnoreCase(request.getMethod())) {

        String action = request.getParameter("action");

        try (Connection con = Database.getConnection()) {

            if ("add".equals(action)) {

                String name = request.getParameter("name");
                String usn = request.getParameter("usn");
                String department = request.getParameter("department");
                String email = request.getParameter("email");
                String password = request.getParameter("password");

                name = name == null ? "" : name.trim();
                usn = usn == null ? "" : usn.trim().toUpperCase();
                department = department == null ? "" : department.trim();
                email = email == null ? "" : email.trim();
                password = password == null ? "" : password;

                if (name.isEmpty() || usn.isEmpty()
                        || email.isEmpty() || password.isEmpty()) {

                    error = "Please fill in all required student details.";

                } else if (!email.matches("^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$")) {

                    error = "Please enter a valid email address.";

                } else {

                    String hashedPassword = hashPassword(password);

                    String sql =
                        "INSERT INTO students " +
                        "(name, usn, department, email, password) " +
                        "VALUES (?, ?, ?, ?, ?)";

                    try (PreparedStatement ps = con.prepareStatement(sql)) {

                        ps.setString(1, name);
                        ps.setString(2, usn);
                        ps.setString(3, department);
                        ps.setString(4, email);
                        ps.setString(5, hashedPassword);

                        ps.executeUpdate();
                    }

                    message = "Student registered successfully!";
                }

            } else if ("update".equals(action)) {

                int id = Integer.parseInt(
                    request.getParameter("studentId")
                );

                String name = request.getParameter("name");
                String usn = request.getParameter("usn");
                String department = request.getParameter("department");
                String email = request.getParameter("email");

                name = name == null ? "" : name.trim();
                usn = usn == null ? "" : usn.trim().toUpperCase();
                department = department == null ? "" : department.trim();
                email = email == null ? "" : email.trim();

                if (name.isEmpty() || usn.isEmpty() || email.isEmpty()) {

                    error = "Name, USN and email are required.";
                    editId = id;
                    editName = name;
                    editUsn = usn;
                    editDepartment = department;
                    editEmail = email;

                } else if (!email.matches("^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$")) {

                    error = "Please enter a valid email address.";
                    editId = id;
                    editName = name;
                    editUsn = usn;
                    editDepartment = department;
                    editEmail = email;

                } else {

                    String sql =
                        "UPDATE students SET name = ?, usn = ?, " +
                        "department = ?, email = ? WHERE student_id = ?";

                    try (PreparedStatement ps = con.prepareStatement(sql)) {

                        ps.setString(1, name);
                        ps.setString(2, usn);
                        ps.setString(3, department);
                        ps.setString(4, email);
                        ps.setInt(5, id);

                        int updated = ps.executeUpdate();

                        if (updated == 1) {
                            message = "Student details updated successfully!";
                            editId = 0;
                        } else {
                            error = "Student record was not found.";
                        }
                    }
                }

            } else if ("delete".equals(action)) {

                int id = Integer.parseInt(
                    request.getParameter("studentId")
                );

                String checkSql =
                    "SELECT COUNT(*) FROM issued_books WHERE student_id = ?";

                int issueCount = 0;

                try (PreparedStatement check = con.prepareStatement(checkSql)) {

                    check.setInt(1, id);

                    try (ResultSet rs = check.executeQuery()) {
                        if (rs.next()) {
                            issueCount = rs.getInt(1);
                        }
                    }
                }

                if (issueCount > 0) {

                    error = "This student has borrowing records and cannot be deleted.";

                } else {

                    try (PreparedStatement ps = con.prepareStatement(
                            "DELETE FROM students WHERE student_id = ?")) {

                        ps.setInt(1, id);

                        if (ps.executeUpdate() == 1) {
                            message = "Student deleted successfully!";
                        } else {
                            error = "Student record was not found.";
                        }
                    }
                }
            }

        } catch (SQLException e) {

            String dbError = e.getMessage() == null
                ? "" : e.getMessage().toLowerCase();

            if (dbError.contains("students.usn")) {
                error = "This USN is already registered.";
            } else if (dbError.contains("students.email")) {
                error = "This email is already registered.";
            } else if (dbError.contains("unique")) {
                error = "This USN or email is already registered.";
            } else {
                error = "Database error. Could not complete the action.";
            }

            e.printStackTrace();

        } catch (Exception e) {

            error = "Could not complete the action.";
            e.printStackTrace();
        }
    }

    if (editId > 0 && editName.isEmpty()) {

        try (Connection con = Database.getConnection();
             PreparedStatement ps = con.prepareStatement(
                 "SELECT name, usn, department, email " +
                 "FROM students WHERE student_id = ?")) {

            ps.setInt(1, editId);

            try (ResultSet rs = ps.executeQuery()) {

                if (rs.next()) {
                    editName = rs.getString("name");
                    editUsn = rs.getString("usn");
                    editDepartment = rs.getString("department");
                    editEmail = rs.getString("email");

                    if (editName == null) editName = "";
                    if (editUsn == null) editUsn = "";
                    if (editDepartment == null) editDepartment = "";
                    if (editEmail == null) editEmail = "";

                } else {
                    editId = 0;
                    error = "Student record was not found.";
                }
            }

        } catch (Exception e) {
            editId = 0;
            error = "Could not load student details.";
            e.printStackTrace();
        }
    }

    int totalStudents = 0;
%>

<!DOCTYPE html>
<html lang="en">

<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Students | BookNest</title>

    <style>
        * {
            box-sizing: border-box;
            margin: 0;
            padding: 0;
        }

        body {
            font-family: Arial, sans-serif;
            background: #f6f5f0;
            color: #263b32;
        }

        .layout {
            display: flex;
            min-height: 100vh;
        }

        .sidebar {
            width: 245px;
            flex-shrink: 0;
            background: #243b32;
            color: white;
            padding: 32px 22px;
        }

        .brand {
            font-size: 25px;
            font-weight: bold;
            margin-bottom: 55px;
        }

        .brand span {
            color: #c5d5bd;
        }

        .nav-label {
            color: #a9b8ae;
            font-size: 11px;
            letter-spacing: 2px;
            margin-bottom: 18px;
        }

        .nav-link {
            display: block;
            padding: 13px 15px;
            margin-bottom: 9px;
            color: #e5ebe6;
            text-decoration: none;
            border-radius: 8px;
            font-size: 14px;
        }

        .nav-link.active,
        .nav-link:hover {
            background: #3c574a;
        }

        .main {
            flex: 1;
            min-width: 0;
            padding: 40px;
        }

        .topbar {
            display: flex;
            justify-content: space-between;
            align-items: center;
            gap: 15px;
            margin-bottom: 35px;
        }

        h1 {
            font-size: 30px;
        }

        .subtitle {
            color: #7b8980;
            margin-top: 8px;
            font-size: 14px;
        }

        .admin {
            background: white;
            padding: 12px 18px;
            border-radius: 30px;
            font-size: 13px;
        }

        .panel {
            background: white;
            padding: 25px;
            border-radius: 13px;
            border: 1px solid #e9e9e2;
            margin-bottom: 25px;
        }

        h2 {
            font-size: 19px;
            margin-bottom: 20px;
        }

        .form-grid {
            display: grid;
            grid-template-columns: repeat(4, 1fr);
            gap: 15px;
        }

        label {
            display: block;
            font-size: 13px;
            margin-bottom: 8px;
            color: #52645a;
        }

        input {
            width: 100%;
            padding: 12px;
            border: 1px solid #dfe4dc;
            border-radius: 7px;
            font-size: 14px;
            outline: none;
        }

        input:focus {
            border-color: #527563;
        }

        button {
            border: none;
            border-radius: 7px;
            padding: 11px 15px;
            cursor: pointer;
            font-size: 13px;
        }

        .add-button,
        .update-button {
            margin-top: 18px;
            background: #29483a;
            color: white;
        }

        .table-wrap {
            overflow-x: auto;
        }

        table {
            width: 100%;
            border-collapse: collapse;
            min-width: 760px;
        }

        th, td {
            padding: 15px 12px;
            text-align: left;
            border-bottom: 1px solid #edf0eb;
            font-size: 13px;
        }

        th {
            color: #7b8980;
            font-weight: normal;
        }

        .edit-button {
            background: #e8f0e9;
            color: #29483a;
            text-decoration: none;
            display: inline-block;
            padding: 10px 14px;
            border-radius: 7px;
        }

        .delete-button {
            background: #f8e9e7;
            color: #a13c36;
        }

        .message, .error {
            padding: 13px;
            border-radius: 8px;
            margin-bottom: 18px;
            font-size: 13px;
        }

        .message {
            background: #e8f2e9;
            color: #39724e;
        }

        .error {
            background: #f8e9e7;
            color: #a13c36;
        }

        .empty {
            color: #89958d;
            padding: 20px 0;
            font-size: 14px;
        }

        .cancel-link {
            display: inline-block;
            margin-top: 18px;
            margin-left: 10px;
            color: #52645a;
            text-decoration: none;
            font-size: 13px;
        }

        .edit-note {
            color: #7b8980;
            font-size: 13px;
            margin-top: -10px;
            margin-bottom: 20px;
        }

        @media(max-width: 1000px) {
            .form-grid {
                grid-template-columns: repeat(2, 1fr);
            }
        }

        @media(max-width: 600px) {
            .layout {
                display: block;
            }

            .sidebar {
                width: 100%;
                padding: 20px;
            }

            .brand {
                margin-bottom: 20px;
            }

            .nav-label {
                margin-bottom: 8px;
            }

            .nav-link {
                display: inline-block;
                margin: 3px;
                padding: 10px;
            }

            .main {
                padding: 25px 16px;
            }

            .topbar {
                align-items: flex-start;
                flex-direction: column;
            }

            .panel {
                padding: 18px;
            }

            .form-grid {
                grid-template-columns: 1fr;
            }
        }
    </style>
</head>

<body>

<div class="layout">

    <aside class="sidebar">

        <div class="brand">booknest<span>.</span></div>

        <p class="nav-label">MAIN MENU</p>

        <a href="dashboard.jsp" class="nav-link">Overview</a>
        <a href="books.jsp" class="nav-link">Books</a>
        <a href="students.jsp" class="nav-link active">Students</a>
        <a href="issue-books.jsp" class="nav-link">Issue & Return</a>

    </aside>

    <main class="main">

        <div class="topbar">

            <div>
                <h1>Students</h1>
                <p class="subtitle">Manage registered student records.</p>
            </div>

            <div class="admin">
                Administrator · <%= escapeHTML(
                    (String) session.getAttribute("username")) %>
            </div>

        </div>

        <% if (!message.isEmpty()) { %>
            <div class="message"><%= escapeHTML(message) %></div>
        <% } %>

        <% if (!error.isEmpty()) { %>
            <div class="error"><%= escapeHTML(error) %></div>
        <% } %>

        <% if (editId > 0) { %>

            <section class="panel">

                <h2>Edit student details</h2>

                <p class="edit-note">
                    Update the information below. The student's password
                    and borrowing history will remain unchanged.
                </p>

                <form method="post" action="students.jsp">

                    <input type="hidden" name="action" value="update">
                    <input type="hidden" name="studentId"
                           value="<%= editId %>">

                    <div class="form-grid">

                        <div>
                            <label>Student name *</label>
                            <input type="text" name="name"
                                   value="<%= escapeHTML(editName) %>" required>
                        </div>

                        <div>
                            <label>USN *</label>
                            <input type="text" name="usn"
                                   value="<%= escapeHTML(editUsn) %>"
                                   style="text-transform: uppercase;" required>
                        </div>

                        <div>
                            <label>Department</label>
                            <input type="text" name="department"
                                   value="<%= escapeHTML(editDepartment) %>">
                        </div>

                        <div>
                            <label>Email address *</label>
                            <input type="email" name="email"
                                   value="<%= escapeHTML(editEmail) %>" required>
                        </div>

                    </div>

                    <button type="submit" class="update-button">
                        Save Changes
                    </button>

                    <a href="students.jsp" class="cancel-link">
                        Cancel
                    </a>

                </form>

            </section>

        <% } else { %>

            <section class="panel">

                <h2>Register a student</h2>

                <form method="post" action="students.jsp">

                    <input type="hidden" name="action" value="add">

                    <div class="form-grid">

                        <div>
                            <label>Student name *</label>
                            <input type="text" name="name"
                                   placeholder="Enter student name" required>
                        </div>

                        <div>
                            <label>USN *</label>
                            <input type="text" name="usn"
                                   placeholder="e.g. 1OX25AI001"
                                   style="text-transform: uppercase;" required>
                        </div>

                        <div>
                            <label>Department</label>
                            <input type="text" name="department"
                                   placeholder="e.g. AIML">
                        </div>

                        <div>
                            <label>Email address *</label>
                            <input type="email" name="email"
                                   placeholder="Enter email address"
                                   autocomplete="off" required>
                        </div>

                        <div>
                            <label>Initial password *</label>
                            <input type="password" name="password"
                                   placeholder="Create student password"
                                   autocomplete="new-password" required>
                        </div>

                    </div>

                    <button type="submit" class="add-button">
                        + Register Student
                    </button>

                </form>

            </section>

        <% } %>

        <section class="panel">

            <h2>Registered students</h2>

            <div class="table-wrap">

                <table>

                    <tr>
                        <th>ID</th>
                        <th>Name</th>
                        <th>USN</th>
                        <th>Department</th>
                        <th>Email</th>
                        <th>Action</th>
                    </tr>

                    <%
                        try (Connection con = Database.getConnection();
                             PreparedStatement ps = con.prepareStatement(
                                 "SELECT student_id, name, usn, department, email " +
                                 "FROM students ORDER BY student_id DESC");
                             ResultSet rs = ps.executeQuery()) {

                            while (rs.next()) {

                                totalStudents++;

                                String studentEmail = rs.getString("email");
                    %>

                    <tr>

                        <td><%= rs.getInt("student_id") %></td>

                        <td><%= escapeHTML(rs.getString("name")) %></td>

                        <td><%= escapeHTML(rs.getString("usn")) %></td>

                        <td><%= escapeHTML(rs.getString("department")) %></td>

                        <td>
                            <%= studentEmail == null || studentEmail.trim().isEmpty()
                                ? "Not provided"
                                : escapeHTML(studentEmail) %>
                        </td>

                        <td>

                            <a class="edit-button"
                               href="students.jsp?edit=<%= rs.getInt("student_id") %>">
                                Edit
                            </a>

                            <form method="post"
                                  action="students.jsp"
                                  style="display:inline;"
                                  onsubmit="return confirm('Delete this student?');">

                                <input type="hidden" name="action" value="delete">

                                <input type="hidden" name="studentId"
                                       value="<%= rs.getInt("student_id") %>">

                                <button type="submit" class="delete-button">
                                    Delete
                                </button>

                            </form>

                        </td>

                    </tr>

                    <%
                            }

                        } catch (Exception e) {

                            e.printStackTrace();
                    %>

                    <tr>
                        <td colspan="6">
                            Could not load student records. Check server output.
                        </td>
                    </tr>

                    <%
                        }
                    %>

                </table>

            </div>

            <% if (totalStudents == 0) { %>
                <p class="empty">No students registered yet.</p>
            <% } %>

        </section>

    </main>

</div>

</body>
</html>
