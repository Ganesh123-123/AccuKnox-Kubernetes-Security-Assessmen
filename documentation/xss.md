# Vulnerability Demonstration B: Cross-Site Scripting (XSS)

> **Lab Safety Notice:** All demonstrations are designed exclusively for the locally isolated DVWA instance running on `http://localhost:8080` using harmless proof-of-concept payloads.

---

## 1. Reflected vs. Stored XSS

**Cross-Site Scripting (XSS)** occurs when a web application includes untrusted user input in an HTML response without proper context-aware output encoding or sanitization, causing the victim's browser to execute attacker-supplied JavaScript.

| Type | How It Works | Persistence | Typical Delivery |
| :--- | :--- | :--- | :--- |
| **Reflected XSS** | Malicious input in an HTTP request (e.g., URL query parameter) is immediately echoed back in the response HTML. | Non-persistent (single request/response) | Crafted phishing link sent to a victim |
| **Stored XSS** | Malicious input is saved in the application database (e.g., guestbook, comment, profile) and served to every user who views that page. | Persistent (stored in DB) | Every user visiting the affected page |

---

## 2. Vulnerable DVWA Modules

1. **Reflected XSS:**
   - **Module:** `XSS (Reflected)`
   - **URL Path:** `http://localhost:8080/vulnerabilities/xss_r/`
   - **Input Field:** `What's your name?` (`name` GET parameter)
2. **Stored XSS:**
   - **Module:** `XSS (Stored)`
   - **URL Path:** `http://localhost:8080/vulnerabilities/xss_s/`
   - **Input Fields:** `Name` and `Message` in the guestbook form

---

## 3. Harmless JavaScript Payloads & Browser Execution

- **Harmless Reflected XSS Payload:**
  ```html
  <script>alert('DVWA-XSS-Lab')</script>
  ```
- **Harmless Stored XSS Payload (Message field):**
  ```html
  <script>alert('DVWA-Stored-XSS')</script>
  ```
- **How Browser-Side Script Execution Occurs:**
  1. In DVWA (`Low` security mode), PHP outputs `$_GET['name']` directly inside `<pre>Hello $_GET['name']</pre>` with no HTML encoding.
  2. When the browser parses the HTTP response, it treats `<script>...</script>` as an executable HTML script tag rather than plain text.
  3. The browser's JavaScript engine executes `alert(...)` inside the **origin** of `http://localhost:8080`, giving any real malicious script access to the DOM, local storage, and non-`HttpOnly` cookies (`document.cookie`).
- **Live Execution Status:** **Pending user action** — waiting for WSL2 + Docker Desktop + Minikube cluster startup to run live against `http://localhost:8080` and capture browser dialog/DOM screenshots.
- **Evidence Screenshot Reference:** `../evidence/screenshots/xss-reflected-demo.png` *(to be captured during live verification)*

---

## 4. Prevention & Secure Coding Techniques

1. **Context-Aware Output Encoding (Primary Defense):**
   Convert special HTML characters (`<`, `>`, `&`, `"`, `'`) into safe HTML entities before rendering user data in HTML body context:
   ```php
   echo 'Hello ' . htmlspecialchars($_GET['name'], ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
   ```
2. **Content Security Policy (CSP) Headers:**
   Configure HTTP response headers (e.g., `Content-Security-Policy: default-src 'self'; script-src 'self'`) to block inline `<script>` execution even if an encoding flaw exists.
3. **`HttpOnly` and `SameSite` Cookie Flags:**
   Mark session cookies (`PHPSESSID`) as `HttpOnly` so client-side JavaScript cannot read session tokens via `document.cookie`.
4. **HTML Sanitization for Rich Text:**
   When rich HTML formatting must be allowed, sanitize input with an allowlist library such as DOMPurify.
