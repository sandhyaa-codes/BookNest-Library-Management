
package com.mycompany.librarymanagementsystem;

import jakarta.servlet.ServletContextEvent;
import jakarta.servlet.ServletContextListener;
import jakarta.servlet.annotation.WebListener;

@WebListener
public class DatabaseInitializer implements ServletContextListener {

    @Override
    public void contextInitialized(ServletContextEvent event) {
        try {
            Database.initialize();
            System.out.println("BookNest is ready!");
        } catch (Exception e) {
            e.printStackTrace();
        }
    }
}
