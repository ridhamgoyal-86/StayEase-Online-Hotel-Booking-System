-- STAYEASE: PHASE 3 - DATABASE TABLES AND SAMPLE DATA
-- MySQL 8.0+ compatible conversion of the SQLite-compatible SQL documented in Phase 3.
-- Source: StayEase Phase 3 report, pages 6-8. Run this file first.

CREATE DATABASE IF NOT EXISTS StayEase;
USE StayEase;

SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS Cancellation;
DROP TABLE IF EXISTS Hotel_Amenity;
DROP TABLE IF EXISTS Amenity;
DROP TABLE IF EXISTS Review;
DROP TABLE IF EXISTS Payment;
DROP TABLE IF EXISTS Booking_Room;
DROP TABLE IF EXISTS Booking;
DROP TABLE IF EXISTS Hotel_Staff;
DROP TABLE IF EXISTS Room;
DROP TABLE IF EXISTS Guest;
DROP TABLE IF EXISTS Room_Type;
DROP TABLE IF EXISTS Hotel;
SET FOREIGN_KEY_CHECKS = 1;

CREATE TABLE Hotel (
    Hotel_ID INT PRIMARY KEY,
    Hotel_Name VARCHAR(150) NOT NULL,
    Address VARCHAR(255) NOT NULL,
    City VARCHAR(100) NOT NULL,
    State VARCHAR(100) NOT NULL,
    Country VARCHAR(100) NOT NULL,
    Postal_Code VARCHAR(20),
    Phone VARCHAR(30) NOT NULL,
    Email VARCHAR(255) NOT NULL UNIQUE,
    Star_Rating TINYINT NOT NULL CHECK (Star_Rating BETWEEN 1 AND 5)
) ENGINE=InnoDB;

CREATE TABLE Room_Type (
    Room_Type_ID INT PRIMARY KEY,
    Type_Name VARCHAR(80) NOT NULL UNIQUE,
    Description VARCHAR(255),
    Max_Guests INT NOT NULL CHECK (Max_Guests > 0)
) ENGINE=InnoDB;

CREATE TABLE Guest (
    Guest_ID INT PRIMARY KEY,
    First_Name VARCHAR(100) NOT NULL,
    Last_Name VARCHAR(100) NOT NULL,
    Email VARCHAR(255) NOT NULL UNIQUE,
    Phone VARCHAR(30),
    Password_Hash VARCHAR(255) NOT NULL,
    Date_Of_Birth DATE,
    Created_At DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE Room (
    Room_ID INT PRIMARY KEY,
    Hotel_ID INT NOT NULL,
    Room_Type_ID INT NOT NULL,
    Room_Number VARCHAR(30) NOT NULL,
    Floor_No INT,
    Nightly_Rate DECIMAL(12,2) NOT NULL CHECK (Nightly_Rate >= 0),
    Room_Status VARCHAR(40) NOT NULL DEFAULT 'Available',
    UNIQUE (Hotel_ID, Room_Number),
    FOREIGN KEY (Hotel_ID) REFERENCES Hotel(Hotel_ID),
    FOREIGN KEY (Room_Type_ID) REFERENCES Room_Type(Room_Type_ID)
) ENGINE=InnoDB;

CREATE TABLE Hotel_Staff (
    Staff_ID INT PRIMARY KEY,
    Hotel_ID INT NOT NULL,
    First_Name VARCHAR(100) NOT NULL,
    Last_Name VARCHAR(100) NOT NULL,
    Email VARCHAR(255) NOT NULL UNIQUE,
    Phone VARCHAR(30),
    Job_Title VARCHAR(100) NOT NULL,
    Is_Manager TINYINT NOT NULL DEFAULT 0 CHECK (Is_Manager IN (0,1)),
    FOREIGN KEY (Hotel_ID) REFERENCES Hotel(Hotel_ID)
) ENGINE=InnoDB;

CREATE TABLE Booking (
    Booking_ID INT PRIMARY KEY,
    Guest_ID INT NOT NULL,
    Hotel_ID INT NOT NULL,
    Booking_Date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Check_In DATE NOT NULL,
    Check_Out DATE NOT NULL,
    Guest_Count INT NOT NULL CHECK (Guest_Count > 0),
    Booking_Status VARCHAR(40) NOT NULL DEFAULT 'Confirmed',
    Total_Amount DECIMAL(12,2) NOT NULL CHECK (Total_Amount >= 0),
    Special_Request TEXT,
    CHECK (Check_Out > Check_In),
    FOREIGN KEY (Guest_ID) REFERENCES Guest(Guest_ID),
    FOREIGN KEY (Hotel_ID) REFERENCES Hotel(Hotel_ID)
) ENGINE=InnoDB;

CREATE TABLE Booking_Room (
    Booking_ID INT NOT NULL,
    Room_ID INT NOT NULL,
    Room_Rate DECIMAL(12,2) NOT NULL CHECK (Room_Rate >= 0),
    Guests_In_Room INT NOT NULL CHECK (Guests_In_Room > 0),
    PRIMARY KEY (Booking_ID, Room_ID),
    FOREIGN KEY (Booking_ID) REFERENCES Booking(Booking_ID) ON DELETE CASCADE,
    FOREIGN KEY (Room_ID) REFERENCES Room(Room_ID)
) ENGINE=InnoDB;

CREATE TABLE Payment (
    Payment_ID INT PRIMARY KEY,
    Booking_ID INT NOT NULL,
    Payment_Date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Amount DECIMAL(12,2) NOT NULL CHECK (Amount > 0),
    Payment_Method VARCHAR(50) NOT NULL,
    Payment_Status VARCHAR(30) NOT NULL DEFAULT 'Pending',
    Transaction_Reference VARCHAR(100) UNIQUE,
    FOREIGN KEY (Booking_ID) REFERENCES Booking(Booking_ID) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE Review (
    Review_ID INT PRIMARY KEY,
    Guest_ID INT NOT NULL,
    Hotel_ID INT NOT NULL,
    Rating TINYINT NOT NULL CHECK (Rating BETWEEN 1 AND 5),
    Comments TEXT,
    Review_Date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (Guest_ID) REFERENCES Guest(Guest_ID),
    FOREIGN KEY (Hotel_ID) REFERENCES Hotel(Hotel_ID)
) ENGINE=InnoDB;

CREATE TABLE Amenity (
    Amenity_ID INT PRIMARY KEY,
    Amenity_Name VARCHAR(100) NOT NULL UNIQUE,
    Description VARCHAR(255)
) ENGINE=InnoDB;

CREATE TABLE Hotel_Amenity (
    Hotel_ID INT NOT NULL,
    Amenity_ID INT NOT NULL,
    PRIMARY KEY (Hotel_ID, Amenity_ID),
    FOREIGN KEY (Hotel_ID) REFERENCES Hotel(Hotel_ID) ON DELETE CASCADE,
    FOREIGN KEY (Amenity_ID) REFERENCES Amenity(Amenity_ID) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE Cancellation (
    Cancellation_ID INT PRIMARY KEY,
    Booking_ID INT NOT NULL UNIQUE,
    Cancellation_Date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Reason VARCHAR(255),
    Refund_Amount DECIMAL(12,2) NOT NULL DEFAULT 0 CHECK (Refund_Amount >= 0),
    Cancellation_Status VARCHAR(40) NOT NULL DEFAULT 'Requested',
    FOREIGN KEY (Booking_ID) REFERENCES Booking(Booking_ID)
) ENGINE=InnoDB;

-- Fictional sample records from the Phase 3 report.
INSERT INTO Hotel VALUES
(1,'StayEase Grand','12 Lake Road','Chandigarh','Punjab','India','160001','0172-4000000','grand@stayease.example',5),
(2,'StayEase Comfort','8 Mall Road','Patiala','Punjab','India','147001','0175-4000000','comfort@stayease.example',4);

INSERT INTO Room_Type VALUES
(1,'Standard','Comfortable standard room',2),
(2,'Deluxe','Larger room with upgraded facilities',3),
(3,'Suite','Separate living area',4);

INSERT INTO Guest VALUES
(1,'Aarav','Sharma','aarav@example.test','9876500001','hash_demo_1','2004-04-12','2026-01-01 10:00:00'),
(2,'Meera','Kaur','meera@example.test','9876500002','hash_demo_2','2003-09-20','2026-01-02 11:00:00');

INSERT INTO Room VALUES
(101,1,1,'101',1,2500,'Available'),
(102,1,2,'201',2,3800,'Available'),
(201,2,1,'101',1,2200,'Available');

INSERT INTO Hotel_Staff VALUES
(1,1,'Rohan','Verma','rohan@stayease.example','9876500101','Receptionist',0),
(2,1,'Isha','Kapoor','isha@stayease.example','9876500102','Manager',1);

INSERT INTO Booking VALUES
(5001,1,1,'2026-11-01 10:00:00','2026-12-10','2026-12-12',2,'Confirmed',5000,'Late check-in'),
(5002,2,1,'2026-11-02 12:00:00','2026-12-15','2026-12-17',2,'Completed',7600,NULL);

INSERT INTO Booking_Room VALUES
(5001,101,2500,2),
(5002,102,3800,2);

INSERT INTO Payment VALUES
(9001,5001,'2026-11-01 10:05:00',5000,'Card','Successful','TXN-5001'),
(9002,5002,'2026-11-02 12:05:00',7600,'UPI','Successful','TXN-5002');

INSERT INTO Review VALUES
(7001,2,1,5,'Very comfortable stay','2026-11-03 15:00:00');

INSERT INTO Amenity VALUES
(1,'Wi-Fi','Wireless internet access'),
(2,'Swimming Pool','Outdoor swimming pool'),
(3,'Parking','On-site parking');

INSERT INTO Hotel_Amenity VALUES
(1,1),(1,2),(1,3),(2,1),(2,3);

INSERT INTO Cancellation VALUES
(8001,5002,'2026-11-04 09:00:00','Guest requested cancellation',0,'Processed');

-- Basic verification queries
SHOW TABLES;
SELECT * FROM Booking;
SELECT * FROM Payment;
