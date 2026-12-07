# Vulnerability Demonstration A: SQL Injection (SQLi)

> **Lab Safety Notice:** All demonstrations are designed exclusively for the locally isolated DVWA instance running on `http://localhost:8080`. Never target external or production systems.

---

## 1. What is SQL Injection?

**SQL Injection (SQLi)** is a web security vulnerability that occurs when untrusted user input is concatenated directly into a database SQL query without proper parameterization or escaping. This allows an attacker to alter the query's logic, bypass authentication, read unauthorized records, or modify database contents.

---

## 2. Vulnerable DVWA Module & Input Field

- **Module:** `SQL Injection`
- **URL Path:** `http://localhost:8080/vulnerabilities/sqli/`
- **DVWA Security Level:** `Low`
- **Vulnerable Input Field:** `User ID` (`id` GET parameter)
- **Expected Normal Behavior:** Entering `1` returns the single user matching ID `1` (`First name: admin`, `Surname: admin`).

---

## 3. Underlying Vulnerable Code Pattern

In DVWA (`Low` security mode), the PHP backend builds the SQL query using raw string interpolation:

```php
$id = $_REQUEST[ 'id' ];
$query = "SELECT first_name, last_name FROM users WHERE user_id = '$id';";
$result = mysqli_query($GLOBALS["___mysqli_ston"], $query);
```

Because `$id` is placed directly inside single quotes (`'$id'`), any single quote (`'`) supplied by the user breaks out of the data literal and injects new SQL syntax.

---

## 4. Harmless Test Payload & Expected Response

- **Harmless Test Payload:**
  ```text
  1' OR '1'='1
  ```
- **Resulting SQL Query Executed by Database:**
  ```sql
  SELECT first_name, last_name FROM users WHERE user_id = '1' OR '1'='1';
  ```
- **Why It Works:** Because `'1'='1'` always evaluates to `TRUE`, the `WHERE` clause matches every row in the `users` table instead of only user `1`.
- **Live Execution Status:** **Pending user action** — waiting for WSL2 + Docker Desktop + Minikube cluster startup to run live against `http://localhost:8080/vulnerabilities/sqli/` and capture real response output.
- **Evidence Screenshot Reference:** `../evidence/screenshots/sqli-demo.png` *(to be captured during live verification)*

---

## 5. Prevention & Secure Coding Techniques

1. **Parameterized Queries / Prepared Statements (Primary Defense):**
   Separate SQL code from user-supplied data using bound parameters (e.g., PHP PDO or `mysqli_prepare`):
   ```php
   $stmt = $pdo->prepare('SELECT first_name, last_name FROM users WHERE user_id = :id');
   $stmt->execute(['id' => $id]);
   ```
2. **Strict Input Validation & Type Casting:**
   For numeric identifiers, enforce integer casting (`(int)$id` or `filter_var($id, FILTER_VALIDATE_INT)`).
3. **Principle of Least Privilege on Database Accounts:**
   Ensure the web application's database user only has `SELECT`/`INSERT`/`UPDATE` permissions on required tables—never `FILE`, `SUPER`, or admin privileges.
4. **Defense-in-Depth in Kubernetes:**
   - Restrict database network access with `NetworkPolicy` so only the backend web pod can reach port `3306`.
   - Disable detailed database error messages in production to prevent information leakage.
