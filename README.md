# LibrarySystem

A self-contained **SQL Server (T-SQL)** database script for managing a small library's books, members, loans, availability, fines, and checkout/return workflows. It includes sample seed data with relative dates, a reporting view, analytical queries, stored procedures with concurrency control and business rules, and practice challenges.

---

## Features

- **Relational Schema (`Books`, `Members`, `Loans`)** with primary/foreign keys, default constraints, unique email enforcement, and check constraints on copy counts and loan/due/return dates.
- **Performance Indexes** on `Loans` for open loans, per-member lookups, and per-book lookups.
- **Dynamic Sample Data** using relative day offsets from `CAST(GETDATE() AS DATE)`, covering returned history, active loans, overdue items, due-today edge cases, a single-copy book, an unborrowed book, an inactive member, and a member with no loans.
- **`vw_CurrentLoans` View** showing active (`ReturnDate IS NULL`) loans, days past due (negative values indicate days remaining), and an `IsOverdue` flag.
- **Reporting & Analytics Queries** covering active loans, overdue fines (`R2.00/day`), top-borrowed books (`TOP WITH TIES` and `DENSE_RANK`), shelf availability, late-return history, inactive/never-borrowed members, and popular genres.
- **Transactional Stored Procedures (`usp_CheckoutBook`, `usp_ReturnBook`)** enforcing active member status, zero overdue books, a 3-book active loan limit, available copy checks, concurrency locking (`UPDLOCK, HOLDLOCK`), and fine calculation upon return.
- **Practice Challenges (`C1`–`C6`)** with ready-to-run reference queries.

---

## Prerequisites

- **Microsoft SQL Server** (or **Azure SQL Database** / **SQL Server Express** / **LocalDB**) supporting `CREATE OR ALTER PROCEDURE`, `THROW`, `NVARCHAR`, and `DATEADD`/`DATEDIFF`.
- A SQL client such as **SQL Server Management Studio (SSMS)**, **Azure Data Studio**, or **sqlcmd**.

---

## Quick Start

1. Open your SQL client and connect to a SQL Server instance.
2. Run the `CREATE DATABASE LibrarySystem;` statement first if your environment does not allow creating a database and switching context in a single batch without `USE LibrarySystem;`.
3. Switch to the `LibrarySystem` database context (`USE LibrarySystem;`) before running the table, view, procedure, and query sections if executing them separately.
4. Execute the script in order from Section 1 through Section 6 (and Section 7 when practicing).

> **Note:** Because sample loan dates and due dates are computed relative to `GETDATE()`, overdue status and fine totals shift dynamically day to day. Re-running the sample `INSERT` blocks without cleaning up existing rows will add duplicate seed records.

---

## Database Schema

### `Books`

| Column | Type | Constraints / Notes |
| :--- | :--- | :--- |
| `BookID` | `INT` | `IDENTITY(1,1)`, `PRIMARY KEY` |
| `Title` | `NVARCHAR(200)` | `NOT NULL` |
| `Author` | `NVARCHAR(150)` | `NOT NULL` |
| `Genre` | `NVARCHAR(50)` | `NOT NULL` |
| `PublishedYear` | `SMALLINT` | `NULL` |
| `TotalCopies` | `INT` | `NOT NULL`, default `1`, `CHECK (TotalCopies >= 0)` |

### `Members`

| Column | Type | Constraints / Notes |
| :--- | :--- | :--- |
| `MemberID` | `INT` | `IDENTITY(1,1)`, `PRIMARY KEY` |
| `FirstName` | `NVARCHAR(50)` | `NOT NULL` |
| `LastName` | `NVARCHAR(50)` | `NOT NULL` |
| `Email` | `NVARCHAR(120)` | `NOT NULL`, `UNIQUE` (`UQ_Members_Email`) |
| `JoinDate` | `DATE` | `NOT NULL`, default current date (`CAST(GETDATE() AS DATE)`) |
| `IsActive` | `BIT` | `NOT NULL`, default `1` |

### `Loans`

| Column | Type | Constraints / Notes |
| :--- | :--- | :--- |
| `LoanID` | `INT` | `IDENTITY(1,1)`, `PRIMARY KEY` |
| `BookID` | `INT` | `NOT NULL`, foreign key to `Books(BookID)` |
| `MemberID` | `INT` | `NOT NULL`, foreign key to `Members(MemberID)` |
| `LoanDate` | `DATE` | `NOT NULL` |
| `DueDate` | `DATE` | `NOT NULL`, `CHECK (DueDate >= LoanDate)` |
| `ReturnDate` | `DATE` | `NULL` (`NULL` indicates an active/unreturned loan), `CHECK (ReturnDate IS NULL OR ReturnDate >= LoanDate)` |

### Indexes

- `IX_Loans_Open` on `(ReturnDate, DueDate)`
- `IX_Loans_Member` on `(MemberID)`
- `IX_Loans_Book` on `(BookID)`

---

## Views & Stored Procedures

### `vw_CurrentLoans`
Returns currently unreturned loans (`ReturnDate IS NULL`) joined with `Members` and `Books`, including `MemberName`, `LoanDate`, `DueDate`, `DaysPastDue`, and `IsOverdue` (`1` when `DueDate` is strictly before the current date, `0` otherwise).

### `usp_CheckoutBook`
```sql
EXEC usp_CheckoutBook
    @MemberID = 8,
    @BookID   = 11,
    @LoanDays = 14; -- optional, defaults to 14
