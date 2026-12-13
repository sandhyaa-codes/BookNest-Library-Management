
<%@ page import="java.sql.*" %>
<%@ page import="com.mycompany.librarymanagementsystem.Database" %>

<%
    if (!"admin".equals(session.getAttribute("role"))) {
        response.sendRedirect("login.html");
        return;
    }

    int totalBooks = 0;
    int totalStudents = 0;
    int issuedBooks = 0;
    int availableBooks = 0;
    String dbError = "";

    try (Connection con = Database.getConnection();
         Statement stmt = con.createStatement();
         ResultSet rs = stmt.executeQuery(
             "SELECT " +
             "(SELECT COUNT(*) FROM books), " +
             "(SELECT COUNT(*) FROM students), " +
             "(SELECT COUNT(*) FROM issued_books WHERE return_date IS NULL), " +
             "(SELECT COUNT(*) FROM books WHERE available = 1)"
         )) {

        if (rs.next()) {
            totalBooks = rs.getInt(1);
            totalStudents = rs.getInt(2);
            issuedBooks = rs.getInt(3);
            availableBooks = rs.getInt(4);
        }

    } catch (Exception e) {
        dbError = e.getMessage();
        e.printStackTrace();
    }
%>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Dashboard | BookNest</title>

    <style>
        * {
            margin: 0;
            padding: 0;
            box-sizing: border-box;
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
            background: #243b32;
            color: white;
            padding: 32px 22px;
            flex-shrink: 0;
            display: flex;
            flex-direction: column;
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

        .logout-link {
            display: block;
            padding: 13px 15px;
            margin-top: auto;
            color: #f0c5bd;
            text-decoration: none;
            border-radius: 8px;
            font-size: 14px;
        }

        .logout-link:hover {
            background: #3c574a;
        }

        .main {
            flex: 1;
            padding: 45px;
            min-width: 0;
        }

        .topbar {
            display: flex;
            justify-content: space-between;
            align-items: center;
            gap: 15px;
            margin-bottom: 45px;
        }

        .topbar p {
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

        h1 {
            font-size: 30px;
            font-weight: 600;
        }

        .section-title {
            font-size: 18px;
            margin-bottom: 20px;
        }

        .cards {
            display: grid;
            grid-template-columns: repeat(4, minmax(0, 1fr));
            gap: 18px;
        }

        .card {
            background: white;
            padding: 25px 20px;
            border-radius: 13px;
            border: 1px solid #e9e9e2;
        }

        .card p {
            color: #7d8981;
            font-size: 13px;
            margin-bottom: 20px;
        }

        .card h2 {
            font-size: 32px;
            font-weight: 600;
        }

        .welcome {
            margin-top: 35px;
            padding: 30px;
            background: #e7ede4;
            border-radius: 13px;
        }

        .welcome h2 {
            font-size: 20px;
            margin-bottom: 10px;
        }

        .welcome p {
            color: #66766c;
            font-size: 14px;
            line-height: 1.6;
        }

        .error {
            color: #a13c36;
            margin-top: 20px;
            font-size: 13px;
        }

        @media (max-width: 900px) {
            .cards {
                grid-template-columns: repeat(2, 1fr);
            }
        }

        @media (max-width: 600px) {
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

            .logout-link {
                display: inline-block;
                margin-top: 12px;
                padding: 10px;
            }

            .main {
                padding: 25px 18px;
            }

            .topbar {
                align-items: flex-start;
                flex-direction: column;
                margin-bottom: 30px;
            }

            .cards {
                grid-template-columns: 1fr 1fr;
                gap: 10px;
            }

            .card {
                padding: 18px 14px;
            }

            .card h2 {
                font-size: 26px;
            }
        }
    </style>
</head>

<body>

<div class="layout">

    <aside class="sidebar">

        <div class="brand">booknest<span>.</span></div>

        <p class="nav-label">MAIN MENU</p>

        <a href="dashboard.jsp" class="nav-link active">Overview</a>
        <a href="books.jsp" class="nav-link">Books</a>
        <a href="students.jsp" class="nav-link">Students</a>
        <a href="issue-books.jsp" class="nav-link">Issue & Return</a>

        <a href="logout" class="logout-link">Logout ?</a>

    </aside>

    <main class="main">

        <div class="topbar">
            <div>
                <h1>Dashboard</h1>
                <p>Here's what's happening in your library.</p>
            </div>

            <div class="admin">
                Administrator · <%= session.getAttribute("username") %>
            </div>
        </div>

        <h2 class="section-title">Library overview</h2>

        <div class="cards">

            <div class="card">
                <p>Total Books</p>
                <h2><%= totalBooks %></h2>
            </div>

            <div class="card">
                <p>Available Books</p>
                <h2><%= availableBooks %></h2>
            </div>

            <div class="card">
                <p>Registered Students</p>
                <h2><%= totalStudents %></h2>
            </div>

            <div class="card">
                <p>Currently Issued</p>
                <h2><%= issuedBooks %></h2>
            </div>

        </div>

        <div class="welcome">
            <h2>Welcome to BookNest.</h2>
            <p>
                Your library management space is ready.
                Manage books, keep track of students,
                and monitor book circulation from one place.
            </p>
        </div>

        <% if (!dbError.isEmpty()) { %>
            <p class="error">Database error: <%= dbError %></p>
        <% } %>

    </main>

</div>

</body>
</html>
