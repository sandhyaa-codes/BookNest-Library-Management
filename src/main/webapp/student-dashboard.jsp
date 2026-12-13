
<%@ page import="java.sql.*" %>
<%@ page import="java.util.*" %>
<%@ page import="com.mycompany.librarymanagementsystem.Database" %>

<%!
    private String escapeHTML(String value) {
        if (value == null) return "";

        return value.replace("&", "&amp;")
                    .replace("<", "&lt;")
                    .replace(">", "&gt;")
                    .replace("\"", "&quot;")
                    .replace("'", "&#39;");
    }
%>

<%
    if (!"student".equals(session.getAttribute("role"))
            || session.getAttribute("studentId") == null) {
        response.sendRedirect("login.html");
        return;
    }

    int studentId = (Integer) session.getAttribute("studentId");

    String studentName = (String) session.getAttribute("studentName");
    String usn = (String) session.getAttribute("usn");

    if (studentName == null) studentName = "Student";
    if (usn == null) usn = "";

    String department = "";
    String email = "";

    String search = request.getParameter("search");
    if (search == null) search = "";
    search = search.trim();

    String reservationMessage = "";
    String reservationError = "";

    int currentlyBorrowed = 0;
    int dueSoon = 0;
    int overdue = 0;
    int availableBooks = 0;

    List<Map<String, String>> books = new ArrayList<>();
    List<Map<String, String>> history = new ArrayList<>();
    List<Map<String, String>> reservations = new ArrayList<>();

    String dbError = "";

    // Handle reservation request
    if ("POST".equalsIgnoreCase(request.getMethod())
            && "reserve".equals(request.getParameter("action"))) {

        try {
            int bookId = Integer.parseInt(request.getParameter("bookId"));

            try (Connection con = Database.getConnection()) {

                int available = -1;

                try (PreparedStatement ps = con.prepareStatement(
                        "SELECT available FROM books WHERE book_id = ?")) {

                    ps.setInt(1, bookId);

                    try (ResultSet rs = ps.executeQuery()) {
                        if (rs.next()) {
                            available = rs.getInt("available");
                        }
                    }
                }

                if (available == -1) {
                    reservationError = "Book not found.";

                } else if (available == 1) {
                    reservationError = "This book is available. You can request it from the library directly.";

                } else {

                    boolean alreadyRequested = false;

                    try (PreparedStatement ps = con.prepareStatement(
                            "SELECT reservation_id FROM reservations " +
                            "WHERE book_id = ? AND student_id = ? " +
                            "AND status IN ('Pending', 'Approved')")) {

                        ps.setInt(1, bookId);
                        ps.setInt(2, studentId);

                        try (ResultSet rs = ps.executeQuery()) {
                            alreadyRequested = rs.next();
                        }
                    }

                    if (alreadyRequested) {
                        reservationError = "You already have an active reservation for this book.";

                    } else {

                        try (PreparedStatement ps = con.prepareStatement(
                                "INSERT INTO reservations " +
                                "(book_id, student_id, status) VALUES (?, ?, 'Pending')")) {

                            ps.setInt(1, bookId);
                            ps.setInt(2, studentId);
                            ps.executeUpdate();
                        }

                        reservationMessage = "Reservation request submitted successfully!";
                    }
                }
            }

        } catch (Exception e) {
            reservationError = "Unable to submit reservation. Please try again.";
            e.printStackTrace();
        }
    }

    try (Connection con = Database.getConnection()) {

        // Student profile
        try (PreparedStatement ps = con.prepareStatement(
                "SELECT department, email FROM students WHERE student_id = ?")) {

            ps.setInt(1, studentId);

            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    department = rs.getString("department");
                    email = rs.getString("email");
                }
            }
        }

        // Dashboard statistics
        String countSQL =
            "SELECT " +
            "(SELECT COUNT(*) FROM issued_books WHERE student_id = ? AND return_date IS NULL), " +
            "(SELECT COUNT(*) FROM issued_books WHERE student_id = ? AND return_date IS NULL " +
            "AND date(due_date) >= date('now') AND date(due_date) <= date('now', '+3 days')), " +
            "(SELECT COUNT(*) FROM issued_books WHERE student_id = ? AND return_date IS NULL " +
            "AND date(due_date) < date('now')), " +
            "(SELECT COUNT(*) FROM books WHERE available = 1)";

        try (PreparedStatement ps = con.prepareStatement(countSQL)) {
            ps.setInt(1, studentId);
            ps.setInt(2, studentId);
            ps.setInt(3, studentId);

            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    currentlyBorrowed = rs.getInt(1);
                    dueSoon = rs.getInt(2);
                    overdue = rs.getInt(3);
                    availableBooks = rs.getInt(4);
                }
            }
        }

        // Browse books
        String bookSQL =
            "SELECT book_id, title, author, category, available FROM books ";

        if (!search.isEmpty()) {
            bookSQL += "WHERE title LIKE ? OR author LIKE ? ";
        }

        bookSQL += "ORDER BY title COLLATE NOCASE ASC";

        try (PreparedStatement ps = con.prepareStatement(bookSQL)) {

            if (!search.isEmpty()) {
                ps.setString(1, "%" + search + "%");
                ps.setString(2, "%" + search + "%");
            }

            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    Map<String, String> item = new HashMap<>();

                    item.put("id", rs.getString("book_id"));
                    item.put("title", rs.getString("title"));
                    item.put("author", rs.getString("author"));
                    item.put("category", rs.getString("category"));
                    item.put("available", rs.getString("available"));

                    books.add(item);
                }
            }
        }

        // Borrowing history
        String historySQL =
            "SELECT b.title, b.author, ib.issue_date, ib.due_date, ib.return_date " +
            "FROM issued_books ib JOIN books b ON ib.book_id = b.book_id " +
            "WHERE ib.student_id = ? ORDER BY ib.issue_id DESC";

        try (PreparedStatement ps = con.prepareStatement(historySQL)) {
            ps.setInt(1, studentId);

            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    Map<String, String> item = new HashMap<>();

                    item.put("title", rs.getString("title"));
                    item.put("author", rs.getString("author"));
                    item.put("issueDate", rs.getString("issue_date"));
                    item.put("dueDate", rs.getString("due_date"));
                    item.put("returnDate", rs.getString("return_date"));

                    history.add(item);
                }
            }
        }

        // Reservation history
        String reservationSQL =
            "SELECT r.reservation_id, b.title, b.author, " +
            "r.request_date, r.status " +
            "FROM reservations r " +
            "JOIN books b ON r.book_id = b.book_id " +
            "WHERE r.student_id = ? " +
            "ORDER BY r.reservation_id DESC";

        try (PreparedStatement ps = con.prepareStatement(reservationSQL)) {
            ps.setInt(1, studentId);

            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    Map<String, String> item = new HashMap<>();

                    item.put("title", rs.getString("title"));
                    item.put("author", rs.getString("author"));
                    item.put("date", rs.getString("request_date"));
                    item.put("status", rs.getString("status"));

                    reservations.add(item);
                }
            }
        }

    } catch (Exception e) {
        dbError = "Unable to load dashboard information. Please try again.";
        e.printStackTrace();
    }
%>

<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Student Dashboard | BookNest</title>

<style>
* { box-sizing: border-box; }

body {
    margin: 0;
    font-family: Arial, sans-serif;
    background: #f5f4ef;
    color: #263b32;
}

header {
    background: #203b30;
    color: white;
    padding: 20px 7%;
    display: flex;
    justify-content: space-between;
    align-items: center;
}

.brand {
    font-size: 25px;
    font-weight: bold;
    letter-spacing: 1px;
}

.brand span { color: #c5d5bd; }

.logout {
    color: white;
    text-decoration: none;
    border: 1px solid #a9b8ae;
    padding: 9px 17px;
    border-radius: 7px;
    font-size: 13px;
}

.container {
    max-width: 1150px;
    margin: 38px auto;
    padding: 0 22px;
}

.welcome { margin-bottom: 30px; }

.welcome h1 {
    font-size: 29px;
    margin-bottom: 10px;
}

.welcome p, .subtitle {
    color: #748078;
    font-size: 14px;
}

.student-info {
    display: flex;
    flex-wrap: wrap;
    gap: 15px 25px;
    margin-top: 15px;
    font-size: 13px;
}

.section {
    margin-top: 38px;
    scroll-margin-top: 20px;
}

.section-heading { margin-bottom: 17px; }

.section-heading h2 {
    font-size: 19px;
    margin: 0;
}

.section-heading p {
    color: #849087;
    font-size: 12px;
}

.stats {
    display: grid;
    grid-template-columns: repeat(4, 1fr);
    gap: 17px;
}

.stat-card, .card {
    background: white;
    padding: 23px;
    border-radius: 12px;
    border: 1px solid #e9eae4;
}

.stat-card p {
    color: #7a877e;
    font-size: 13px;
}

.stat-card h2 {
    font-size: 31px;
    margin: 0;
}

.stat-note {
    color: #98a198;
    font-size: 11px;
}

.search-form {
    display: flex;
    gap: 10px;
    max-width: 520px;
}

input {
    min-width: 0;
    padding: 12px;
    border: 1px solid #dce1da;
    border-radius: 7px;
    font-size: 13px;
}

.search-form input { flex: 1; }

button {
    border: none;
    border-radius: 7px;
    padding: 10px 15px;
    cursor: pointer;
    font-size: 12px;
}

.search-button, .reserve-button {
    background: #294738;
    color: white;
}

.reserve-button:hover, .search-button:hover {
    background: #3c5b49;
}

.table-wrapper { overflow-x: auto; }

table {
    width: 100%;
    border-collapse: collapse;
    min-width: 650px;
}

th, td {
    padding: 14px 12px;
    text-align: left;
    border-bottom: 1px solid #e9ece7;
    font-size: 13px;
}

th {
    color: #65766a;
    background: #fafaf7;
}

.available, .pending, .approved, .rejected, .unavailable {
    display: inline-block;
    padding: 7px 11px;
    border-radius: 20px;
    font-size: 11px;
    font-weight: bold;
    white-space: nowrap;
}

.available { background: #e6efe5; color: #426849; }
.unavailable { background: #f2e9e4; color: #9a5546; }
.pending { background: #f5efd9; color: #806526; }
.approved { background: #e6efe5; color: #426849; }
.rejected { background: #f5e4e0; color: #a44439; }

.message {
    padding: 13px;
    border-radius: 8px;
    margin-bottom: 15px;
    font-size: 13px;
    background: #e6efe5;
    color: #426849;
}

.error {
    padding: 13px;
    border-radius: 8px;
    margin-bottom: 15px;
    font-size: 13px;
    background: #f5e4e0;
    color: #a44439;
}

.empty {
    text-align: center;
    color: #849087;
    padding: 25px;
}

.profile-grid {
    display: grid;
    grid-template-columns: repeat(2, 1fr);
    gap: 15px;
}

.profile-item {
    padding: 15px;
    background: #f8f8f4;
    border-radius: 8px;
}

.profile-item p {
    color: #879187;
    font-size: 11px;
}

.profile-item h4 {
    font-size: 14px;
    overflow-wrap: anywhere;
}

footer {
    text-align: center;
    padding: 30px;
    color: #8a948b;
    font-size: 12px;
}

@media(max-width: 850px) {
    .stats { grid-template-columns: repeat(2, 1fr); }
}

@media(max-width: 600px) {
    header { padding: 18px 20px; }
    .brand { font-size: 22px; }
    .container { margin: 28px auto; padding: 0 16px; }
    .welcome h1 { font-size: 24px; }
    .stat-card { padding: 17px 14px; }
    .stat-card h2 { font-size: 26px; }
    .card { padding: 17px; }
    .profile-grid { grid-template-columns: 1fr; }
    .search-form { width: 100%; }
}
</style>
</head>

<body>

<header>
    <div class="brand">booknest<span>.</span></div>
    <a href="logout" class="logout">Logout</a>
</header>

<div class="container">

<section class="welcome">
    <h1>Welcome, <%= escapeHTML(studentName) %>!</h1>
    <p>Here's an overview of your library activity.</p>

    <div class="student-info">
        <span>USN: <strong><%= escapeHTML(usn) %></strong></span>
        <% if (department != null && !department.isEmpty()) { %>
            <span>Department: <strong><%= escapeHTML(department) %></strong></span>
        <% } %>
    </div>
</section>

<% if (!dbError.isEmpty()) { %>
    <div class="error"><%= escapeHTML(dbError) %></div>
<% } else { %>

<% if (!reservationMessage.isEmpty()) { %>
    <div class="message"><%= escapeHTML(reservationMessage) %></div>
<% } %>

<% if (!reservationError.isEmpty()) { %>
    <div class="error"><%= escapeHTML(reservationError) %></div>
<% } %>

<!-- OVERVIEW -->

<section class="section">
    <div class="section-heading">
        <h2>Library Overview</h2>
        <p>A quick look at your library activity.</p>
    </div>

    <div class="stats">
        <div class="stat-card">
            <p>Currently Borrowed</p>
            <h2><%= currentlyBorrowed %></h2>
            <span class="stat-note">Books with you</span>
        </div>

        <div class="stat-card">
            <p>Due Soon</p>
            <h2><%= dueSoon %></h2>
            <span class="stat-note">Due within 3 days</span>
        </div>

        <div class="stat-card">
            <p>Overdue</p>
            <h2><%= overdue %></h2>
            <span class="stat-note">Past their due date</span>
        </div>

        <div class="stat-card">
            <p>Available Books</p>
            <h2><%= availableBooks %></h2>
            <span class="stat-note">Available in the library</span>
        </div>
    </div>
</section>

<!-- BOOK CATALOGUE -->

<section class="section" id="browse">
    <div class="section-heading">
        <h2>Browse Books</h2>
        <p>Search the library collection and request unavailable books.</p>
    </div>

    <div class="card">

        <form method="get" action="student-dashboard.jsp#browse"
              class="search-form">
            <input type="text" name="search"
                   placeholder="Search by title or author..."
                   value="<%= escapeHTML(search) %>">
            <button class="search-button" type="submit">Search</button>
        </form>

        <div class="table-wrapper" style="margin-top:20px;">
            <table>
                <thead>
                    <tr>
                        <th>Book Title</th>
                        <th>Author</th>
                        <th>Category</th>
                        <th>Availability</th>
                        <th>Action</th>
                    </tr>
                </thead>

                <tbody>
                <% if (books.isEmpty()) { %>
                    <tr>
                        <td colspan="5" class="empty">No books found.</td>
                    </tr>
                <% } else { %>

                    <% for (Map<String, String> book : books) { %>
                    <tr>
                        <td><strong><%= escapeHTML(book.get("title")) %></strong></td>
                        <td><%= escapeHTML(book.get("author")) %></td>
                        <td><%= escapeHTML(book.get("category")) %></td>

                        <td>
                            <% if ("1".equals(book.get("available"))) { %>
                                <span class="available">Available</span>
                            <% } else { %>
                                <span class="unavailable">Currently Borrowed</span>
                            <% } %>
                        </td>

                        <td>
                            <% if ("0".equals(book.get("available"))) { %>
                                <form method="post" action="student-dashboard.jsp#browse">
                                    <input type="hidden" name="action" value="reserve">
                                    <input type="hidden" name="bookId"
                                           value="<%= escapeHTML(book.get("id")) %>">
                                    <button type="submit" class="reserve-button">
                                        Request Reservation
                                    </button>
                                </form>
                            <% } else { %>
                                <span style="color:#718078;">No request needed</span>
                            <% } %>
                        </td>
                    </tr>
                    <% } %>

                <% } %>
                </tbody>
            </table>
        </div>
    </div>
</section>

<!-- RESERVATIONS -->

<section class="section" id="reservations">
    <div class="section-heading">
        <h2>My Reservations</h2>
        <p>Track the status of your book requests.</p>
    </div>

    <div class="card">
        <div class="table-wrapper">
            <table>
                <thead>
                    <tr>
                        <th>Book Title</th>
                        <th>Author</th>
                        <th>Request Date</th>
                        <th>Status</th>
                    </tr>
                </thead>

                <tbody>
                <% if (reservations.isEmpty()) { %>
                    <tr>
                        <td colspan="4" class="empty">
                            You haven't made any reservation requests yet.
                        </td>
                    </tr>
                <% } else { %>

                    <% for (Map<String, String> item : reservations) { %>
                    <tr>
                        <td><strong><%= escapeHTML(item.get("title")) %></strong></td>
                        <td><%= escapeHTML(item.get("author")) %></td>
                        <td><%= escapeHTML(item.get("date")) %></td>
                        <td>
                            <% String status = item.get("status"); %>

                            <% if ("Approved".equals(status)) { %>
                                <span class="approved">Approved</span>
                            <% } else if ("Rejected".equals(status)) { %>
                                <span class="rejected">Rejected</span>
                            <% } else { %>
                                <span class="pending">Pending</span>
                            <% } %>
                        </td>
                    </tr>
                    <% } %>

                <% } %>
                </tbody>
            </table>
        </div>
    </div>
</section>

<!-- BORROWING HISTORY -->

<section class="section" id="history">
    <div class="section-heading">
        <h2>My Borrowing History</h2>
        <p>Your current and previously borrowed books.</p>
    </div>

    <div class="card">
        <div class="table-wrapper">
            <table>
                <thead>
                    <tr>
                        <th>Book Title</th>
                        <th>Author</th>
                        <th>Issue Date</th>
                        <th>Due Date</th>
                        <th>Return Date</th>
                        <th>Status</th>
                    </tr>
                </thead>

                <tbody>
                <% if (history.isEmpty()) { %>
                    <tr>
                        <td colspan="6" class="empty">
                            You haven't borrowed any books yet.
                        </td>
                    </tr>
                <% } else { %>

                    <% for (Map<String, String> item : history) { %>
                    <tr>
                        <td><strong><%= escapeHTML(item.get("title")) %></strong></td>
                        <td><%= escapeHTML(item.get("author")) %></td>
                        <td><%= escapeHTML(item.get("issueDate")) %></td>
                        <td><%= escapeHTML(item.get("dueDate")) %></td>
                        <td>
                            <%= item.get("returnDate") == null
                                ? "Not returned"
                                : escapeHTML(item.get("returnDate")) %>
                        </td>
                        <td>
                            <% if (item.get("returnDate") != null) { %>
                                <span class="approved">Returned</span>
                            <% } else { %>
                                <span class="pending">Borrowed</span>
                            <% } %>
                        </td>
                    </tr>
                    <% } %>

                <% } %>
                </tbody>
            </table>
        </div>
    </div>
</section>

<!-- PROFILE -->

<section class="section" id="profile">
    <div class="section-heading">
        <h2>My Profile</h2>
        <p>Your registered student information.</p>
    </div>

    <div class="card">
        <div class="profile-grid">
            <div class="profile-item">
                <p>Student Name</p>
                <h4><%= escapeHTML(studentName) %></h4>
            </div>

            <div class="profile-item">
                <p>University Seat Number</p>
                <h4><%= escapeHTML(usn) %></h4>
            </div>

            <div class="profile-item">
                <p>Department</p>
                <h4><%= department == null || department.isEmpty()
                    ? "Not available" : escapeHTML(department) %></h4>
            </div>

            <div class="profile-item">
                <p>Email Address</p>
                <h4><%= email == null || email.isEmpty()
                    ? "Not available" : escapeHTML(email) %></h4>
            </div>
        </div>
    </div>
</section>

<% } %>

</div>

<footer>BookNest · Student Library Portal</footer>

</body>
</html>
