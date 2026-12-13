
<%@ page import="java.sql.*" %>
<%@ page import="com.mycompany.librarymanagementsystem.Database" %>

<%!
    public String escapeHTML(String value) {
        if (value == null) return "";

        return value.replace("&", "&amp;")
                    .replace("<", "&lt;")
                    .replace(">", "&gt;")
                    .replace("\"", "&quot;")
                    .replace("'", "&#39;");
    }
%>

<%
    if (!"admin".equals(session.getAttribute("role"))) {
        response.sendRedirect("login.html");
        return;
    }

    String message = "";
    String error = "";

    if ("POST".equalsIgnoreCase(request.getMethod())) {

        String action = request.getParameter("action");

        try (Connection con = Database.getConnection()) {

            if ("add".equals(action)) {

                String title = request.getParameter("title");
                String author = request.getParameter("author");
                String category = request.getParameter("category");

                if (title == null || title.trim().isEmpty()
                        || author == null || author.trim().isEmpty()) {

                    error = "Title and author are required.";

                } else {

                    String sql =
                        "INSERT INTO books (title, author, category) VALUES (?, ?, ?)";

                    try (PreparedStatement ps = con.prepareStatement(sql)) {
                        ps.setString(1, title.trim());
                        ps.setString(2, author.trim());
                        ps.setString(3, category == null ? "" : category.trim());
                        ps.executeUpdate();
                    }

                    message = "Book added successfully!";
                }

            } else if ("delete".equals(action)) {

                int id = Integer.parseInt(request.getParameter("bookId"));

                try (PreparedStatement ps = con.prepareStatement(
                        "DELETE FROM books WHERE book_id = ?")) {

                    ps.setInt(1, id);

                    int rows = ps.executeUpdate();

                    message = rows > 0
                        ? "Book deleted successfully!"
                        : "Book not found.";
                }

            } else if ("reservation".equals(action)) {

                int reservationId =
                    Integer.parseInt(request.getParameter("reservationId"));

                String decision = request.getParameter("decision");

                if ("approve".equals(decision)) {

                    int bookId = -1;

                    try (PreparedStatement ps = con.prepareStatement(
                            "SELECT book_id FROM reservations " +
                            "WHERE reservation_id = ? AND status = 'Pending'")) {

                        ps.setInt(1, reservationId);

                        try (ResultSet rs = ps.executeQuery()) {
                            if (rs.next()) {
                                bookId = rs.getInt("book_id");
                            }
                        }
                    }

                    if (bookId == -1) {

                        error = "Reservation not found or already processed.";

                    } else {

                        int available = 0;

                        try (PreparedStatement ps = con.prepareStatement(
                                "SELECT available FROM books WHERE book_id = ?")) {

                            ps.setInt(1, bookId);

                            try (ResultSet rs = ps.executeQuery()) {
                                if (rs.next()) {
                                    available = rs.getInt("available");
                                }
                            }
                        }

                        if (available != 1) {

                            error = "This book is still unavailable. Approve the request after it is returned.";

                        } else {

                            try (PreparedStatement ps = con.prepareStatement(
                                    "UPDATE reservations SET status = 'Approved' " +
                                    "WHERE reservation_id = ? AND status = 'Pending'")) {

                                ps.setInt(1, reservationId);
                                ps.executeUpdate();
                            }

                            message = "Reservation approved successfully!";
                        }
                    }

                } else if ("reject".equals(decision)) {

                    try (PreparedStatement ps = con.prepareStatement(
                            "UPDATE reservations SET status = 'Rejected' " +
                            "WHERE reservation_id = ? AND status = 'Pending'")) {

                        ps.setInt(1, reservationId);

                        int rows = ps.executeUpdate();

                        message = rows > 0
                            ? "Reservation rejected."
                            : "Reservation not found or already processed.";
                    }

                } else {
                    error = "Invalid reservation action.";
                }
            }

        } catch (Exception e) {
            error = "Could not complete the action. Please check the details.";
            e.printStackTrace();
        }
    }

    int totalBooks = 0;
%>

<!DOCTYPE html>
<html lang="en">
<head>

<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">

<title>Books | BookNest</title>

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

.brand span { color: #c5d5bd; }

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

.nav-link.active, .nav-link:hover {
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

h1 { font-size: 30px; }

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
    grid-template-columns: repeat(3, 1fr);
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

input:focus { border-color: #527563; }

button {
    border: none;
    border-radius: 7px;
    padding: 10px 14px;
    cursor: pointer;
    font-size: 12px;
}

.add-button {
    margin-top: 18px;
    background: #29483a;
    color: white;
    padding: 12px 18px;
}

.table-wrap { overflow-x: auto; }

table {
    width: 100%;
    border-collapse: collapse;
    min-width: 600px;
}

th, td {
    padding: 14px 12px;
    text-align: left;
    border-bottom: 1px solid #edf0eb;
    font-size: 13px;
}

th {
    color: #7b8980;
    font-weight: normal;
    background: #fafaf7;
}

.status {
    color: #39724e;
    background: #e8f2e9;
    padding: 6px 10px;
    border-radius: 20px;
    font-size: 12px;
}

.delete-button, .reject-button {
    background: #f8e9e7;
    color: #a13c36;
}

.approve-button {
    background: #e8f2e9;
    color: #39724e;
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

.pending {
    color: #806526;
    background: #f5efd9;
    padding: 6px 10px;
    border-radius: 20px;
    font-size: 12px;
}

.approved {
    color: #39724e;
    background: #e8f2e9;
    padding: 6px 10px;
    border-radius: 20px;
    font-size: 12px;
}

.rejected {
    color: #a13c36;
    background: #f8e9e7;
    padding: 6px 10px;
    border-radius: 20px;
    font-size: 12px;
}

.action-buttons {
    display: flex;
    gap: 7px;
}

@media(max-width: 850px) {
    .form-grid { grid-template-columns: 1fr; }
}

@media(max-width: 600px) {
    .layout { display: block; }
    .sidebar { width: 100%; padding: 20px; }
    .brand { margin-bottom: 20px; }
    .nav-label { margin-bottom: 8px; }
    .nav-link {
        display: inline-block;
        margin: 3px;
        padding: 10px;
    }
    .main { padding: 25px 16px; }
    .topbar {
        align-items: flex-start;
        flex-direction: column;
    }
    .panel { padding: 18px; }
}
</style>

</head>

<body>

<div class="layout">

<aside class="sidebar">

    <div class="brand">booknest<span>.</span></div>

    <p class="nav-label">MAIN MENU</p>

    <a href="dashboard.jsp" class="nav-link">Overview</a>
    <a href="books.jsp" class="nav-link active">Books</a>
    <a href="students.jsp" class="nav-link">Students</a>
    <a href="issue-books.jsp" class="nav-link">Issue & Return</a>

</aside>

<main class="main">

<div class="topbar">
    <div>
        <h1>Books</h1>
        <p class="subtitle">Manage your library collection and reservations.</p>
    </div>

    <div class="admin">
        Administrator · <%= escapeHTML((String) session.getAttribute("username")) %>
    </div>
</div>

<% if (!message.isEmpty()) { %>
    <div class="message"><%= escapeHTML(message) %></div>
<% } %>

<% if (!error.isEmpty()) { %>
    <div class="error"><%= escapeHTML(error) %></div>
<% } %>

<!-- ADD BOOK -->

<section class="panel">

    <h2>Add a new book</h2>

    <form method="post" action="books.jsp">
        <input type="hidden" name="action" value="add">

        <div class="form-grid">

            <div>
                <label>Book title *</label>
                <input type="text" name="title"
                       placeholder="Enter book title" required>
            </div>

            <div>
                <label>Author *</label>
                <input type="text" name="author"
                       placeholder="Enter author name" required>
            </div>

            <div>
                <label>Category</label>
                <input type="text" name="category"
                       placeholder="e.g. Fiction">
            </div>

        </div>

        <button type="submit" class="add-button">+ Add Book</button>
    </form>

</section>

<!-- BOOK COLLECTION -->

<section class="panel">

    <h2>Book collection</h2>

    <div class="table-wrap">

        <table>

            <tr>
                <th>ID</th>
                <th>Title</th>
                <th>Author</th>
                <th>Category</th>
                <th>Status</th>
                <th>Action</th>
            </tr>

            <%
                try (Connection con = Database.getConnection();
                     PreparedStatement ps = con.prepareStatement(
                         "SELECT * FROM books ORDER BY book_id DESC");
                     ResultSet rs = ps.executeQuery()) {

                    while (rs.next()) {
                        totalBooks++;
            %>

            <tr>
                <td><%= rs.getInt("book_id") %></td>
                <td><%= escapeHTML(rs.getString("title")) %></td>
                <td><%= escapeHTML(rs.getString("author")) %></td>
                <td><%= escapeHTML(rs.getString("category")) %></td>

                <td>
                    <% if (rs.getInt("available") == 1) { %>
                        <span class="status">Available</span>
                    <% } else { %>
                        <span>Issued</span>
                    <% } %>
                </td>

                <td>
                    <form method="post" action="books.jsp"
                          onsubmit="return confirm('Delete this book?');">

                        <input type="hidden" name="action" value="delete">
                        <input type="hidden" name="bookId"
                               value="<%= rs.getInt("book_id") %>">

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
                    <td colspan="6">Could not load books. Check server output.</td>
                </tr>

            <%
                }
            %>

        </table>

    </div>

    <% if (totalBooks == 0) { %>
        <p class="empty">No books added yet.</p>
    <% } %>

</section>

<!-- RESERVATION MANAGEMENT -->

<section class="panel">

    <h2>Book Reservation Requests</h2>

    <p class="subtitle" style="margin-bottom:20px;">
        Review student requests and approve them when the book becomes available.
    </p>

    <div class="table-wrap">

        <table>

            <tr>
                <th>Request ID</th>
                <th>Student</th>
                <th>USN</th>
                <th>Book</th>
                <th>Request Date</th>
                <th>Status</th>
                <th>Action</th>
            </tr>

            <%
                boolean hasReservations = false;

                try (Connection con = Database.getConnection();
                     PreparedStatement ps = con.prepareStatement(
                        "SELECT r.reservation_id, r.request_date, r.status, " +
                        "s.name, s.usn, b.title " +
                        "FROM reservations r " +
                        "JOIN students s ON r.student_id = s.student_id " +
                        "JOIN books b ON r.book_id = b.book_id " +
                        "ORDER BY r.reservation_id DESC");
                     ResultSet rs = ps.executeQuery()) {

                    while (rs.next()) {
                        hasReservations = true;
                        String status = rs.getString("status");
            %>

            <tr>

                <td><%= rs.getInt("reservation_id") %></td>
                <td><%= escapeHTML(rs.getString("name")) %></td>
                <td><%= escapeHTML(rs.getString("usn")) %></td>
                <td><%= escapeHTML(rs.getString("title")) %></td>
                <td><%= escapeHTML(rs.getString("request_date")) %></td>

                <td>
                    <% if ("Approved".equals(status)) { %>
                        <span class="approved">Approved</span>
                    <% } else if ("Rejected".equals(status)) { %>
                        <span class="rejected">Rejected</span>
                    <% } else { %>
                        <span class="pending">Pending</span>
                    <% } %>
                </td>

                <td>

                    <% if ("Pending".equals(status)) { %>

                        <div class="action-buttons">

                            <form method="post" action="books.jsp">
                                <input type="hidden" name="action" value="reservation">
                                <input type="hidden" name="reservationId"
                                       value="<%= rs.getInt("reservation_id") %>">
                                <input type="hidden" name="decision" value="approve">

                                <button type="submit" class="approve-button">
                                    Approve
                                </button>
                            </form>

                            <form method="post" action="books.jsp"
                                  onsubmit="return confirm('Reject this reservation?');">

                                <input type="hidden" name="action" value="reservation">
                                <input type="hidden" name="reservationId"
                                       value="<%= rs.getInt("reservation_id") %>">
                                <input type="hidden" name="decision" value="reject">

                                <button type="submit" class="reject-button">
                                    Reject
                                </button>
                            </form>

                        </div>

                    <% } else { %>
                        <span style="color:#89958d;">Processed</span>
                    <% } %>

                </td>

            </tr>

            <%
                    }

                } catch (Exception e) {
                    e.printStackTrace();
            %>

                <tr>
                    <td colspan="7">Could not load reservation requests.</td>
                </tr>

            <%
                }
            %>

            <% if (!hasReservations) { %>
                <tr>
                    <td colspan="7" class="empty">
                        No reservation requests yet.
                    </td>
                </tr>
            <% } %>

        </table>

    </div>

</section>

</main>
</div>

</body>
</html>
