
<%@ page import="java.sql.*" %>
<%@ page import="com.mycompany.librarymanagementsystem.Database" %>

<%
    if (!"admin".equals(session.getAttribute("role"))) {
        response.sendRedirect("login.html");
        return;
    }

    String message = "";
    String messageType = "";

    boolean hasAvailableBooks = false;
    boolean bookLoadError = false;

    request.setCharacterEncoding("UTF-8");

    String action = request.getParameter("action");

    // ISSUE BOOK
    if ("issue".equals(action)) {

        Connection con = null;

        try {
            int studentId = Integer.parseInt(request.getParameter("studentId"));
            int bookId = Integer.parseInt(request.getParameter("bookId"));

            con = Database.getConnection();
            con.setAutoCommit(false);

            String updateBook =
                "UPDATE books SET available = 0 " +
                "WHERE book_id = ? AND available = 1";

            PreparedStatement updatePs = con.prepareStatement(updateBook);
            updatePs.setInt(1, bookId);

            int updated = updatePs.executeUpdate();
            updatePs.close();

            if (updated == 0) {
                con.rollback();
                message = "This book has already been borrowed or is currently unavailable. Please check again later.";
                messageType = "error";

            } else {

                String insertIssue =
                    "INSERT INTO issued_books " +
                    "(book_id, student_id, issue_date, due_date) " +
                    "VALUES (?, ?, date('now'), date('now', '+14 days'))";

                PreparedStatement insertPs = con.prepareStatement(insertIssue);
                insertPs.setInt(1, bookId);
                insertPs.setInt(2, studentId);

                insertPs.executeUpdate();
                insertPs.close();

                con.commit();

                message = "Book issued successfully! Due date is 14 days from today.";
                messageType = "success";
            }

        } catch (Exception e) {

            if (con != null) {
                try {
                    con.rollback();
                } catch (Exception ignored) {}
            }

            message = "Unable to issue the book. Please check the selected details.";
            messageType = "error";

        } finally {
            if (con != null) {
                try {
                    con.setAutoCommit(true);
                    con.close();
                } catch (Exception ignored) {}
            }
        }
    }

    // RETURN BOOK
    if ("return".equals(action)) {

        Connection con = null;

        try {
            int issueId = Integer.parseInt(request.getParameter("issueId"));

            con = Database.getConnection();
            con.setAutoCommit(false);

            String findBook =
                "SELECT book_id FROM issued_books " +
                "WHERE issue_id = ? AND return_date IS NULL";

            PreparedStatement findPs = con.prepareStatement(findBook);
            findPs.setInt(1, issueId);

            ResultSet findRs = findPs.executeQuery();

            if (findRs.next()) {

                int bookId = findRs.getInt("book_id");
                findRs.close();
                findPs.close();

                String returnSql =
                    "UPDATE issued_books SET return_date = date('now') " +
                    "WHERE issue_id = ? AND return_date IS NULL";

                PreparedStatement returnPs = con.prepareStatement(returnSql);
                returnPs.setInt(1, issueId);

                int returned = returnPs.executeUpdate();
                returnPs.close();

                if (returned == 1) {

                    String availableSql =
                        "UPDATE books SET available = 1 WHERE book_id = ?";

                    PreparedStatement availablePs =
                        con.prepareStatement(availableSql);

                    availablePs.setInt(1, bookId);
                    availablePs.executeUpdate();
                    availablePs.close();

                    con.commit();

                    message = "Book returned successfully!";
                    messageType = "success";

                } else {
                    con.rollback();
                    message = "This book has already been returned.";
                    messageType = "error";
                }

            } else {
                findRs.close();
                findPs.close();
                con.rollback();

                message = "No active issue record was found.";
                messageType = "error";
            }

        } catch (Exception e) {

            if (con != null) {
                try {
                    con.rollback();
                } catch (Exception ignored) {}
            }

            message = "Unable to return the book.";
            messageType = "error";

        } finally {
            if (con != null) {
                try {
                    con.setAutoCommit(true);
                    con.close();
                } catch (Exception ignored) {}
            }
        }
    }
%>

<!DOCTYPE html>
<html>
<head>
    <title>BookNest | Issue & Return Books</title>
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <style>
        * {
            box-sizing: border-box;
        }

        body {
            margin: 0;
            font-family: Arial, sans-serif;
            background: #f5f4ef;
            color: #26352d;
        }

        header {
            background: #203b30;
            color: white;
            padding: 22px 7%;
        }

        header h2 {
            margin: 0;
            letter-spacing: 1px;
        }

        .container {
            max-width: 1100px;
            margin: 35px auto;
            padding: 0 20px;
        }

        .top {
            margin-bottom: 25px;
        }

        .top a {
            color: #476b55;
            text-decoration: none;
            font-size: 14px;
        }

        .card {
            background: white;
            padding: 25px;
            border-radius: 12px;
            margin-bottom: 25px;
            box-shadow: 0 4px 18px rgba(0,0,0,0.05);
        }

        h3 {
            margin-top: 0;
        }

        label {
            display: block;
            margin: 18px 0 8px;
            font-size: 14px;
        }

        select {
            width: 100%;
            padding: 12px;
            border: 1px solid #d8ded9;
            border-radius: 7px;
            background: white;
        }

        button {
            margin-top: 20px;
            padding: 12px 22px;
            background: #294d3b;
            color: white;
            border: none;
            border-radius: 7px;
            cursor: pointer;
        }

        button:hover {
            background: #1c382a;
        }

        button:disabled {
            background: #a5afa8;
            cursor: not-allowed;
        }

        .return-button {
            background: #64776b;
            margin: 0;
        }

        .message {
            padding: 14px;
            border-radius: 7px;
            margin-bottom: 20px;
        }

        .success {
            background: #e5f2e8;
            color: #245b35;
        }

        .error {
            background: #f9e8e5;
            color: #943b32;
        }

        .availability-message {
            margin-top: 12px;
            padding: 12px;
            border-radius: 7px;
            background: #f9e8e5;
            color: #943b32;
            font-size: 14px;
        }

        table {
            width: 100%;
            border-collapse: collapse;
            min-width: 650px;
        }

        th, td {
            padding: 14px 10px;
            text-align: left;
            border-bottom: 1px solid #e8ebe7;
            font-size: 14px;
        }

        th {
            color: #52665a;
        }

        .table-wrapper {
            overflow-x: auto;
        }

        @media(max-width: 600px) {
            .card {
                padding: 18px;
            }
        }
    </style>
</head>

<body>

<header>
    <h2>BookNest</h2>
</header>

<div class="container">

    <div class="top">
        <a href="dashboard.jsp">? Back to Dashboard</a>
        <h1>Issue & Return Books</h1>
        <p>Manage book borrowing and returns.</p>
    </div>

    <% if (!message.isEmpty()) { %>
        <div class="message <%= messageType %>">
            <%= message %>
        </div>
    <% } %>

    <div class="card">

        <h3>Issue a Book</h3>

        <form method="post" action="issue-books.jsp">

            <input type="hidden" name="action" value="issue">

            <label>Select Student</label>

            <select name="studentId" required>
                <option value="">Choose a student</option>

                <%
                    try (Connection con = Database.getConnection();
                         PreparedStatement ps = con.prepareStatement(
                             "SELECT student_id, name, usn FROM students ORDER BY name");
                         ResultSet rs = ps.executeQuery()) {

                        while (rs.next()) {
                %>

                    <option value="<%= rs.getInt("student_id") %>">
                        <%= rs.getString("name") %> - <%= rs.getString("usn") %>
                    </option>

                <%
                        }
                    } catch (Exception e) {
                %>
                    <option value="">Unable to load students</option>
                <%
                    }
                %>

            </select>

            <label>Select Available Book</label>

            <select name="bookId" required <%= bookLoadError ? "disabled" : "" %>>
                <option value="">Choose a book</option>

                <%
                    try (Connection con = Database.getConnection();
                         PreparedStatement ps = con.prepareStatement(
                             "SELECT book_id, title, author FROM books " +
                             "WHERE available = 1 ORDER BY title");
                         ResultSet rs = ps.executeQuery()) {

                        while (rs.next()) {
                            hasAvailableBooks = true;
                %>

                    <option value="<%= rs.getInt("book_id") %>">
                        <%= rs.getString("title") %> - <%= rs.getString("author") %>
                    </option>

                <%
                        }
                    } catch (Exception e) {
                        bookLoadError = true;
                    }
                %>

            </select>

            <% if (bookLoadError) { %>
                <div class="availability-message">
                    Unable to load books. Please refresh the page and try again.
                </div>

            <% } else if (!hasAvailableBooks) { %>
                <div class="availability-message">
                    All books are currently borrowed or unavailable.
                    Please check again later.
                </div>
            <% } %>

            <button type="submit"
                    <%= (!hasAvailableBooks || bookLoadError) ? "disabled" : "" %>>
                Issue Book
            </button>

        </form>

    </div>

    <div class="card">

        <h3>Currently Issued Books</h3>

        <div class="table-wrapper">

            <table>
                <tr>
                    <th>Book</th>
                    <th>Author</th>
                    <th>Student</th>
                    <th>USN</th>
                    <th>Issue Date</th>
                    <th>Due Date</th>
                    <th>Action</th>
                </tr>

                <%
                    boolean hasIssues = false;

                    String sql =
                        "SELECT ib.issue_id, b.title, b.author, " +
                        "s.name, s.usn, ib.issue_date, ib.due_date " +
                        "FROM issued_books ib " +
                        "JOIN books b ON ib.book_id = b.book_id " +
                        "JOIN students s ON ib.student_id = s.student_id " +
                        "WHERE ib.return_date IS NULL " +
                        "ORDER BY ib.issue_id DESC";

                    try (Connection con = Database.getConnection();
                         PreparedStatement ps = con.prepareStatement(sql);
                         ResultSet rs = ps.executeQuery()) {

                        while (rs.next()) {
                            hasIssues = true;
                %>

                <tr>
                    <td><%= rs.getString("title") %></td>
                    <td><%= rs.getString("author") %></td>
                    <td><%= rs.getString("name") %></td>
                    <td><%= rs.getString("usn") %></td>
                    <td><%= rs.getString("issue_date") %></td>
                    <td><%= rs.getString("due_date") %></td>

                    <td>
                        <form method="post" action="issue-books.jsp"
                              onsubmit="return confirm('Confirm book return?');">

                            <input type="hidden" name="action" value="return">

                            <input type="hidden" name="issueId"
                                   value="<%= rs.getInt("issue_id") %>">

                            <button class="return-button" type="submit">
                                Return
                            </button>

                        </form>
                    </td>
                </tr>

                <%
                        }

                    } catch (Exception e) {
                %>

                <tr>
                    <td colspan="7">Unable to load issued books.</td>
                </tr>

                <%
                    }
                %>

            </table>

            <% if (!hasIssues) { %>
                <p>No books are currently issued.</p>
            <% } %>

        </div>

    </div>

</div>

</body>
</html>
