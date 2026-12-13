
package com.mycompany.librarymanagementsystem;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.sql.Statement;
import java.nio.file.Files;
import java.nio.file.Path;

public class Database {

    private static final String DB_FOLDER =
            System.getProperty("user.home") + "/BookNest";

    private static final String DB_URL =
            "jdbc:sqlite:" + DB_FOLDER + "/booknest.db";

    public static Connection getConnection() throws SQLException {
        try {
            Class.forName("org.sqlite.JDBC");
        } catch (ClassNotFoundException e) {
            throw new SQLException("SQLite driver not found.", e);
        }

        Connection con = DriverManager.getConnection(DB_URL);

        try (Statement stmt = con.createStatement()) {
            stmt.execute("PRAGMA foreign_keys = ON");
        }

        return con;
    }

    public static void initialize() throws Exception {

        Files.createDirectories(Path.of(DB_FOLDER));

        try (Connection con = getConnection();
             Statement stmt = con.createStatement()) {

            stmt.execute("""
                CREATE TABLE IF NOT EXISTS admins (
                    admin_id INTEGER PRIMARY KEY AUTOINCREMENT,
                    username TEXT NOT NULL UNIQUE,
                    password TEXT NOT NULL
                )
            """);

            stmt.execute("""
                CREATE TABLE IF NOT EXISTS books (
                    book_id INTEGER PRIMARY KEY AUTOINCREMENT,
                    title TEXT NOT NULL,
                    author TEXT NOT NULL,
                    category TEXT,
                    available INTEGER DEFAULT 1
                )
            """);

            stmt.execute("""
                CREATE TABLE IF NOT EXISTS students (
                    student_id INTEGER PRIMARY KEY AUTOINCREMENT,
                    name TEXT NOT NULL,
                    usn TEXT UNIQUE,
                    department TEXT,
                    email TEXT UNIQUE,
                    password TEXT
                )
            """);

            stmt.execute("""
                CREATE TABLE IF NOT EXISTS issued_books (
                    issue_id INTEGER PRIMARY KEY AUTOINCREMENT,
                    book_id INTEGER NOT NULL,
                    student_id INTEGER NOT NULL,
                    issue_date TEXT NOT NULL,
                    due_date TEXT NOT NULL,
                    return_date TEXT,
                    FOREIGN KEY(book_id) REFERENCES books(book_id),
                    FOREIGN KEY(student_id) REFERENCES students(student_id)
                )
            """);

            // NEW: Book reservation table
            stmt.execute("""
                CREATE TABLE IF NOT EXISTS reservations (
                    reservation_id INTEGER PRIMARY KEY AUTOINCREMENT,
                    book_id INTEGER NOT NULL,
                    student_id INTEGER NOT NULL,
                    request_date TEXT DEFAULT CURRENT_TIMESTAMP,
                    status TEXT DEFAULT 'Pending',
                    FOREIGN KEY(book_id) REFERENCES books(book_id),
                    FOREIGN KEY(student_id) REFERENCES students(student_id)
                )
            """);

            stmt.executeUpdate("""
                INSERT OR IGNORE INTO admins (username, password)
                VALUES ('admin', 'booknest123')
            """);

            System.out.println("BookNest database initialized!");
        }
    }
}
