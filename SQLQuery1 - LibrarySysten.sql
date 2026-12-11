Create Database LibrarySystem;

-- ---------------------------------------------------------------------
-- 1. Tables
-- ---------------------------------------------------------------------
CREATE TABLE Books (
    BookID        INT IDENTITY(1,1) PRIMARY KEY,
    Title         NVARCHAR(200) NOT NULL,
    Author        NVARCHAR(150) NOT NULL,
    Genre         NVARCHAR(50)  NOT NULL,
    PublishedYear SMALLINT      NULL,
    TotalCopies   INT           NOT NULL CONSTRAINT DF_Books_Copies DEFAULT 1,
    CONSTRAINT CK_Books_Copies CHECK (TotalCopies >= 0)
);

CREATE TABLE Members (
    MemberID   INT IDENTITY(1,1) PRIMARY KEY,
    FirstName  NVARCHAR(50)  NOT NULL,
    LastName   NVARCHAR(50)  NOT NULL,
    Email      NVARCHAR(120) NOT NULL CONSTRAINT UQ_Members_Email UNIQUE,
    JoinDate   DATE          NOT NULL CONSTRAINT DF_Members_Join DEFAULT CAST(GETDATE() AS DATE),
    IsActive   BIT           NOT NULL CONSTRAINT DF_Members_Active DEFAULT 1
);

CREATE TABLE Loans (
    LoanID     INT IDENTITY(1,1) PRIMARY KEY,
    BookID     INT  NOT NULL CONSTRAINT FK_Loans_Books   REFERENCES Books(BookID),
    MemberID   INT  NOT NULL CONSTRAINT FK_Loans_Members REFERENCES Members(MemberID),
    LoanDate   DATE NOT NULL,
    DueDate    DATE NOT NULL,
    ReturnDate DATE NULL,                    -- NULL = still out
    CONSTRAINT CK_Loans_Due    CHECK (DueDate >= LoanDate),
    CONSTRAINT CK_Loans_Return CHECK (ReturnDate IS NULL OR ReturnDate >= LoanDate)
);

-- Indexes for the lookups we do most (open loans, per member, per book)
CREATE INDEX IX_Loans_Open   ON Loans (ReturnDate, DueDate);
CREATE INDEX IX_Loans_Member ON Loans (MemberID);
CREATE INDEX IX_Loans_Book   ON Loans (BookID);
GO

-- ---------------------------------------------------------------------
-- 2. Sample data
-- ---------------------------------------------------------------------
INSERT INTO Books (Title, Author, Genre, PublishedYear, TotalCopies) VALUES
 (N'The Pragmatic Programmer',  N'Andrew Hunt & David Thomas', N'Technology', 1999, 3),  -- 1
 (N'Clean Code',                N'Robert C. Martin',           N'Technology', 2008, 2),  -- 2
 (N'Things Fall Apart',         N'Chinua Achebe',              N'Fiction',    1958, 2),  -- 3
 (N'Long Walk to Freedom',      N'Nelson Mandela',             N'Biography',  1994, 3),  -- 4
 (N'Half of a Yellow Sun',      N'Chimamanda Ngozi Adichie',   N'Fiction',    2006, 2),  -- 5
 (N'Sapiens',                   N'Yuval Noah Harari',          N'History',    2011, 2),  -- 6
 (N'Born a Crime',              N'Trevor Noah',                N'Biography',  2016, 3),  -- 7
 (N'Database System Concepts',  N'Abraham Silberschatz',       N'Technology', 1986, 2),  -- 8
 (N'The Hobbit',                N'J.R.R. Tolkien',             N'Fantasy',    1937, 1),  -- 9
 (N'Atomic Habits',             N'James Clear',                N'Self-help',  2018, 2),  -- 10
 (N'Dune',                      N'Frank Herbert',              N'Sci-Fi',     1965, 1);  -- 11 (never borrowed)

INSERT INTO Members (FirstName, LastName, Email, JoinDate, IsActive) VALUES
 (N'Thabo',  N'Nkosi',          N'thabo.nkosi@example.com',   '2024-02-10', 1),  -- 1
 (N'Lerato', N'Mokoena',        N'lerato.mokoena@example.com','2024-05-03', 1),  -- 2
 (N'Johan',  N'van der Merwe',  N'johan.vdm@example.com',     '2023-11-21', 1),  -- 3
 (N'Aisha',  N'Patel',          N'aisha.patel@example.com',   '2025-01-15', 1),  -- 4
 (N'Sipho',  N'Dlamini',        N'sipho.dlamini@example.com', '2025-03-08', 1),  -- 5
 (N'Emily',  N'Jacobs',         N'emily.jacobs@example.com',  '2025-06-30', 1),  -- 6
 (N'Kagiso', N'Molefe',         N'kagiso.molefe@example.com', '2025-08-12', 1),  -- 7
 (N'Naledi', N'Khumalo',        N'naledi.khumalo@example.com','2026-01-05', 1),  -- 8 (never borrowed)
 (N'Pieter', N'Botha',          N'pieter.botha@example.com',  '2022-09-01', 0);  -- 9 (inactive)

-- Loans are built from "days ago" offsets so they're always relative to today.
-- Loan period = 14 days. ReturnAgo NULL means the book is still out.
DECLARE @Today DATE = CAST(GETDATE() AS DATE);

INSERT INTO Loans (BookID, MemberID, LoanDate, DueDate, ReturnDate)
SELECT v.BookID,
       v.MemberID,
       DATEADD(DAY, -v.LoanAgo,        @Today),
       DATEADD(DAY, 14 - v.LoanAgo,    @Today),
       CASE WHEN v.ReturnAgo IS NULL THEN NULL
            ELSE DATEADD(DAY, -v.ReturnAgo, @Today) END
FROM (VALUES
    -- returned (history)
    ( 1, 1, 120, 110), ( 2, 1, 100,  95), ( 7, 2,  90,  80), ( 7, 3,  75,  60),
    ( 7, 4,  60,  50), ( 4, 2,  80,  70), ( 4, 5,  65,  40), (10, 6,  55,  45),
    (10, 3,  50,  30), ( 6, 4,  45,  35), ( 3, 5,  40,  28), ( 9, 1,  70,  52),
    ( 1, 6,  35,  25), ( 2, 7,  30,  20), ( 5, 2,  28,  20), ( 7, 9, 200, 190),
    -- still out
    ( 7, 5,  10, NULL),   -- not due yet
    ( 7, 6,  25, NULL),   -- overdue 11 days
    (10, 4,  20, NULL),   -- overdue 6 days
    ( 1, 2,   5, NULL),   -- not due yet
    ( 4, 7,  40, NULL),   -- overdue 26 days
    ( 9, 3,  18, NULL),   -- overdue 4 days (only copy -> Hobbit unavailable)
    ( 2, 1,   3, NULL),   -- not due yet
    ( 6, 1,  16, NULL),   -- overdue 2 days
    ( 8, 4,   7, NULL),   -- not due yet
    ( 3, 7,  14, NULL)    -- due TODAY (edge case: not overdue yet)
) AS v(BookID, MemberID, LoanAgo, ReturnAgo);
GO

-- ---------------------------------------------------------------------
-- 3. View: everything currently on loan
-- ---------------------------------------------------------------------
CREATE VIEW vw_CurrentLoans
AS
SELECT  l.LoanID,
        m.MemberID,
        m.FirstName + N' ' + m.LastName              AS MemberName,
        b.BookID,
        b.Title,
        l.LoanDate,
        l.DueDate,
        DATEDIFF(DAY, l.DueDate, CAST(GETDATE() AS DATE)) AS DaysPastDue,  -- negative = days left
        CASE WHEN l.DueDate < CAST(GETDATE() AS DATE) THEN 1 ELSE 0 END AS IsOverdue
FROM    Loans   l
JOIN    Members m ON m.MemberID = l.MemberID
JOIN    Books   b ON b.BookID   = l.BookID
WHERE   l.ReturnDate IS NULL;
GO

/* =====================================================================
   4. THE THREE CORE QUESTIONS
   ===================================================================== */

-- Q1. Who has what out right now?
SELECT  m.FirstName + N' ' + m.LastName AS Member,
        b.Title,
        l.LoanDate,
        l.DueDate
FROM    Loans   l
JOIN    Members m ON m.MemberID = l.MemberID
JOIN    Books   b ON b.BookID   = l.BookID
WHERE   l.ReturnDate IS NULL
ORDER BY Member, l.DueDate;

-- Q2. Which books are overdue, by how much, and what's the fine (R2/day)?
DECLARE @Today DATE = CAST(GETDATE() AS DATE);
DECLARE @FinePerDay DECIMAL(6,2) = 2.00;

SELECT  m.FirstName + N' ' + m.LastName           AS Member,
        m.Email,
        b.Title,
        l.DueDate,
        DATEDIFF(DAY, l.DueDate, @Today)           AS DaysOverdue,
        DATEDIFF(DAY, l.DueDate, @Today) * @FinePerDay AS FineRand
FROM    Loans   l
JOIN    Members m ON m.MemberID = l.MemberID
JOIN    Books   b ON b.BookID   = l.BookID
WHERE   l.ReturnDate IS NULL
  AND   l.DueDate < @Today          -- strictly before today; due today isn't overdue
ORDER BY DaysOverdue DESC;

-- Q3. Most-borrowed titles (top 5, ties included)
SELECT TOP (5) WITH TIES
        b.Title,
        b.Author,
        COUNT(l.LoanID) AS TimesBorrowed
FROM    Books b
JOIN    Loans l ON l.BookID = b.BookID
GROUP BY b.BookID, b.Title, b.Author
ORDER BY TimesBorrowed DESC;

-- Q3b. Same thing with a ranking (window function) - includes never-borrowed books
SELECT  DENSE_RANK() OVER (ORDER BY COUNT(l.LoanID) DESC) AS [Rank],
        b.Title,
        COUNT(l.LoanID) AS TimesBorrowed
FROM    Books b
LEFT JOIN Loans l ON l.BookID = b.BookID
GROUP BY b.BookID, b.Title
ORDER BY [Rank], b.Title;
GO

/* =====================================================================
   5. MORE USEFUL QUERIES
   ===================================================================== */

-- Availability: copies on the shelf right now
SELECT  b.Title,
        b.TotalCopies,
        COUNT(l.LoanID)                 AS CopiesOut,
        b.TotalCopies - COUNT(l.LoanID) AS CopiesAvailable
FROM    Books b
LEFT JOIN Loans l ON l.BookID = b.BookID AND l.ReturnDate IS NULL   -- filter in the JOIN, not WHERE!
GROUP BY b.BookID, b.Title, b.TotalCopies
ORDER BY CopiesAvailable, b.Title;

-- Members with overdue books (one row per member)
SELECT  m.FirstName + N' ' + m.LastName AS Member,
        COUNT(*)                         AS OverdueBooks,
        MAX(DATEDIFF(DAY, l.DueDate, CAST(GETDATE() AS DATE))) AS WorstDaysOverdue
FROM    Loans l
JOIN    Members m ON m.MemberID = l.MemberID
WHERE   l.ReturnDate IS NULL AND l.DueDate < CAST(GETDATE() AS DATE)
GROUP BY m.MemberID, m.FirstName, m.LastName
ORDER BY OverdueBooks DESC, WorstDaysOverdue DESC;

-- Late-return history: books that came back after the due date
SELECT  m.FirstName + N' ' + m.LastName AS Member,
        b.Title,
        l.DueDate,
        l.ReturnDate,
        DATEDIFF(DAY, l.DueDate, l.ReturnDate) AS DaysLate
FROM    Loans l
JOIN    Members m ON m.MemberID = l.MemberID
JOIN    Books   b ON b.BookID   = l.BookID
WHERE   l.ReturnDate > l.DueDate
ORDER BY DaysLate DESC;

-- Members who have never borrowed anything
SELECT  m.FirstName, m.LastName, m.JoinDate
FROM    Members m
WHERE   NOT EXISTS (SELECT 1 FROM Loans l WHERE l.MemberID = m.MemberID);

-- Most popular genre
SELECT  b.Genre, COUNT(*) AS Loans
FROM    Loans l
JOIN    Books b ON b.BookID = l.BookID
GROUP BY b.Genre
ORDER BY Loans DESC;

-- Using the view
SELECT * FROM vw_CurrentLoans WHERE IsOverdue = 1 ORDER BY DaysPastDue DESC;
GO

/* =====================================================================
   6. STORED PROCEDURES: checkout and return with business rules
   ===================================================================== */
CREATE OR ALTER PROCEDURE usp_CheckoutBook
    @MemberID INT,
    @BookID   INT,
    @LoanDays INT = 14
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Today DATE = CAST(GETDATE() AS DATE);

    BEGIN TRANSACTION;

    IF NOT EXISTS (SELECT 1 FROM Members WHERE MemberID = @MemberID AND IsActive = 1)
    BEGIN ROLLBACK; THROW 50001, 'Member does not exist or is inactive.', 1; END

    IF EXISTS (SELECT 1 FROM Loans
               WHERE MemberID = @MemberID AND ReturnDate IS NULL AND DueDate < @Today)
    BEGIN ROLLBACK; THROW 50002, 'Member has overdue books and cannot borrow.', 1; END

    IF (SELECT COUNT(*) FROM Loans WHERE MemberID = @MemberID AND ReturnDate IS NULL) >= 3
    BEGIN ROLLBACK; THROW 50003, 'Member already has the maximum of 3 books out.', 1; END

    -- UPDLOCK/HOLDLOCK stops two people grabbing the last copy at the same time
    DECLARE @Available INT =
        (SELECT b.TotalCopies - (SELECT COUNT(*) FROM Loans l WITH (UPDLOCK, HOLDLOCK)
                                 WHERE l.BookID = b.BookID AND l.ReturnDate IS NULL)
         FROM Books b WHERE b.BookID = @BookID);

    IF @Available IS NULL
    BEGIN ROLLBACK; THROW 50004, 'Book does not exist.', 1; END

    IF @Available <= 0
    BEGIN ROLLBACK; THROW 50005, 'No copies available.', 1; END

    INSERT INTO Loans (BookID, MemberID, LoanDate, DueDate)
    VALUES (@BookID, @MemberID, @Today, DATEADD(DAY, @LoanDays, @Today));

    COMMIT;
    SELECT SCOPE_IDENTITY() AS NewLoanID;
END
GO

CREATE OR ALTER PROCEDURE usp_ReturnBook
    @LoanID INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Today DATE = CAST(GETDATE() AS DATE);

    UPDATE Loans
    SET    ReturnDate = @Today
    WHERE  LoanID = @LoanID AND ReturnDate IS NULL;

    IF @@ROWCOUNT = 0
        THROW 50006, 'Loan not found or already returned.', 1;

    -- Report any fine owed
    SELECT LoanID,
           CASE WHEN DueDate < @Today THEN DATEDIFF(DAY, DueDate, @Today) * 2.00 ELSE 0 END AS FineRand
    FROM   Loans WHERE LoanID = @LoanID;
END
GO

-- Try them out:
-- EXEC usp_CheckoutBook @MemberID = 8, @BookID = 11;   -- works (Naledi borrows Dune)
-- EXEC usp_CheckoutBook @MemberID = 8, @BookID = 9;    -- fails: no copies of The Hobbit
-- EXEC usp_CheckoutBook @MemberID = 7, @BookID = 1;    -- fails: Kagiso has an overdue book
-- EXEC usp_CheckoutBook @MemberID = 9, @BookID = 1;    -- fails: Pieter is inactive
-- SELECT * FROM vw_CurrentLoans;                       -- find a LoanID to return
-- EXEC usp_ReturnBook   @LoanID = 21;                  -- usually Kagiso's Long Walk to Freedom (shows a fine)

/* =====================================================================
   7. PRACTICE CHALLENGES 
   ---------------------------------------------------------------------
   C1. List every book that is currently unavailable (0 copies on shelf).
   C2. For each member, show total loans ever, and how many are out now.
       Include members with zero loans.
   C3. What is the average number of days members keep a book
       (returned loans only)?
   C4. Which member has borrowed the most distinct titles?
   C5. Find books borrowed by more than one different member.
   C6. Total outstanding fines across the whole library.
   ===================================================================== */


-- C1
SELECT b.Title
FROM Books b
LEFT JOIN Loans l ON l.BookID = b.BookID AND l.ReturnDate IS NULL
GROUP BY b.BookID, b.Title, b.TotalCopies
HAVING b.TotalCopies - COUNT(l.LoanID) <= 0;

-- C2
SELECT m.FirstName + N' ' + m.LastName AS Member,
       COUNT(l.LoanID) AS TotalLoans,
       SUM(CASE WHEN l.ReturnDate IS NULL AND l.LoanID IS NOT NULL THEN 1 ELSE 0 END) AS OutNow
FROM Members m
LEFT JOIN Loans l ON l.MemberID = m.MemberID
GROUP BY m.MemberID, m.FirstName, m.LastName
ORDER BY TotalLoans DESC;

-- C3
SELECT AVG(CAST(DATEDIFF(DAY, LoanDate, ReturnDate) AS DECIMAL(6,2))) AS AvgDaysKept
FROM Loans
WHERE ReturnDate IS NOT NULL;

-- C4
SELECT TOP (1) WITH TIES m.FirstName + N' ' + m.LastName AS Member,
       COUNT(DISTINCT l.BookID) AS DistinctTitles
FROM Loans l JOIN Members m ON m.MemberID = l.MemberID
GROUP BY m.MemberID, m.FirstName, m.LastName
ORDER BY DistinctTitles DESC;

-- C5
SELECT b.Title, COUNT(DISTINCT l.MemberID) AS DifferentMembers
FROM Loans l JOIN Books b ON b.BookID = l.BookID
GROUP BY b.BookID, b.Title
HAVING COUNT(DISTINCT l.MemberID) > 1
ORDER BY DifferentMembers DESC;

-- C6
SELECT SUM(DATEDIFF(DAY, DueDate, CAST(GETDATE() AS DATE)) * 2.00) AS TotalOutstandingFines
FROM Loans
WHERE ReturnDate IS NULL AND DueDate < CAST(GETDATE() AS DATE);

