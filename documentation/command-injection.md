# Vulnerability Demonstration C: OS Command Injection

> **Lab Safety Notice:** All demonstrations are designed exclusively for the locally isolated DVWA instance running on `http://localhost:8080` using harmless, read-only local commands (`whoami`, `id`). Never use destructive commands.

---

## 1. What is OS Command Injection?

**OS Command Injection** occurs when an application passes unsafe user-supplied data directly into an operating system shell (`sh`, `bash`, `cmd.exe`) to execute system commands. Unlike SQLi or XSS, Command Injection grants **Remote Code Execution (RCE)** inside the container or host running the application.

---

## 2. Vulnerable DVWA Module & Input Field

- **Module:** `Command Injection`
- **URL Path:** `http://localhost:8080/vulnerabilities/exec/`
- **DVWA Security Level:** `Low`
- **Vulnerable Input Field:** `Enter an IP address:` (`ip` POST parameter)
- **Intended Functionality:** Runs `ping -c 4 <ip>` inside the DVWA container and prints the ping output.

---

## 3. Why Passing Untrusted Input to a Shell is Dangerous

In DVWA (`Low` security mode), the PHP code passes `$target` directly to `shell_exec()`:

```php
$target = $_REQUEST[ 'ip' ];
$cmd = shell_exec( 'ping -c 4 ' . $target );
```

Because `shell_exec()` invokes `/bin/sh -c`, shell metacharacters such as `;`, `&&`, `|`, or `` ` `` act as command separators. An attacker can append arbitrary OS commands that execute with the privileges of the web server process (`www-data`), allowing them to:
- Read sensitive configuration files and environment variables (`env`, `/etc/passwd`)
- Inspect mounted Kubernetes tokens (if `automountServiceAccountToken` is not disabled)
- Download malware or open outbound reverse shells

---

## 4. Harmless Local Test Payload

- **Harmless Test Input:**
  ```text
  127.0.0.1; id; hostname
  ```
- **Resulting Shell Command Executed Inside Container:**
  ```sh
  /bin/sh -c "ping -c 4 127.0.0.1; id; hostname"
  ```
- **Expected Behavior:** The container pings `127.0.0.1` (4 packets) and then appends the output of `id` (showing `uid=33(www-data)`) and `hostname` (showing the Kubernetes Pod name, e.g., `dvwa-...`).
- **Live Execution Status:** **Pending user action** — waiting for WSL2 + Docker Desktop + Minikube cluster startup to run live against `http://localhost:8080/vulnerabilities/exec/` and capture real output.
- **Evidence Screenshot Reference:** `../evidence/screenshots/command-injection-demo.png` *(to be captured during live verification)*

---

## 5. Secure Coding & Kubernetes Prevention Techniques

### Application Layer
1. **Avoid Shell Invocation Entirely:** Use native language APIs/libraries (e.g., socket/ICMP libraries) instead of `shell_exec()`, `system()`, or `exec()`.
2. **Strict Input Validation (Allowlisting):** If `ping` must be used, validate that the input strictly matches an IPv4/IPv6 address:
   ```php
   if (!filter_var($target, FILTER_VALIDATE_IP)) {
       die('Invalid IP address');
   }
   ```
3. **Parameterized Process Execution:** Use APIs that pass arguments as an array without spawning a shell (e.g., `proc_open` with array arguments or Python `subprocess.run(["ping", "-c", "4", ip], shell=False)`).

### Kubernetes & Runtime Layer
1. **Disable ServiceAccount Token Automounting:** Configured in `kubernetes/deployment.yaml` (`automountServiceAccountToken: false`).
2. **Minimal / Distroless Images:** Remove `/bin/sh`, `/bin/bash`, `curl`, and `nc` from production images.
3. **NetworkPolicy Egress Restrictions:** Block outbound reverse shells and lateral scanning.
4. **Runtime Enforcement (KubeArmor / Falco):** Use **KubeArmor** to block `apache2` from spawning `/bin/sh` or reading sensitive paths inline, and **Falco** to alert on unexpected shell executions.
