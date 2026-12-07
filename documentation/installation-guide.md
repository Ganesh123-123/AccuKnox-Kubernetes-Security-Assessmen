# Installation & Setup Guide (Windows 11)

This guide walks through verifying prerequisites, installing missing components, starting a local Minikube Kubernetes cluster with Docker Desktop, and deploying DVWA safely on `localhost`.

---

## 1. Prerequisites

| Tool | Purpose | Minimum / Tested Version |
| :--- | :--- | :--- |
| **Windows 11 + PowerShell** | Host operating system and scripting shell | PowerShell 5.1+ |
| **Docker Desktop** | Container engine (`docker` driver for Minikube) | Docker 29.x (WSL 2 backend recommended) |
| **kubectl** | Kubernetes command-line client | v1.36.x |
| **Minikube** | Single-node local Kubernetes cluster | v1.39.x |
| **Python 3 + `python-pptx`** | Optional: regenerate `.pptx` presentation | Python 3.14+ |

---

## 2. Step-by-Step Verification & Installation

### Step 1: Check Existing Tools
Run the following commands in PowerShell to check what is already installed:

```powershell
docker --version
kubectl version --client
minikube version
```

- **Explanation:** These commands print the installed CLI versions without modifying your system. If any command is not recognized, follow the installation step below.

### Step 2: Install Missing Tools (if needed)

- **Docker Desktop** (includes `kubectl` CLI option):
  ```powershell
  winget install -e --id Docker.DockerDesktop
  ```
  *After installation, launch Docker Desktop from the Start Menu and wait until the status indicates **Engine running**.*

- **kubectl** (if not bundled with Docker Desktop):
  ```powershell
  winget install -e --id Kubernetes.kubectl
  ```

- **Minikube**:
  ```powershell
  winget install -e --id Kubernetes.minikube
  ```
  *Open a new PowerShell window after installation so the updated `PATH` takes effect.*

---

## 3. Starting the Local Kubernetes Cluster

### Step 1: Verify Docker Engine is Running
```powershell
docker info --format "{{.ServerVersion}}"
```
- **Explanation:** Confirms the Docker daemon is active and ready to host the Minikube node container.

### Step 2: Start Minikube with Docker Driver
```powershell
minikube start --driver=docker
```
- **Explanation:** Downloads the Minikube Kubernetes node image (on first run), starts a single-node Kubernetes cluster inside Docker, and configures your `~/.kube/config` context to point to `minikube`.

### Step 3: Verify Cluster Connectivity
```powershell
kubectl cluster-info
kubectl get nodes -o wide
```
- **Explanation:** Confirms `kubectl` can communicate with the Kubernetes API server and that the `minikube` node status is `Ready`.

*Alternatively, run the automated setup script:*
```powershell
.\scripts\setup.ps1
```

---

## 4. Deploying and Accessing DVWA

### Step 1: Apply Kubernetes Manifests
```powershell
kubectl apply -f kubernetes/namespace.yaml
kubectl apply -f kubernetes/deployment.yaml
kubectl apply -f kubernetes/service.yaml
```
- **Explanation:** Creates the isolated `dvwa` namespace, deploys the `vulnerables/web-dvwa` container with resource bounds and health probes, and registers the internal `ClusterIP` service (`dvwa-service`).

### Step 2: Wait for the Pod to Become Ready
```powershell
kubectl rollout status deployment/dvwa -n dvwa --timeout=300s
kubectl get pods -n dvwa
```
- **Explanation:** Confirms the container image pulled successfully and both readiness and liveness probes passed (`1/1 Running`).

### Step 3: Forward Local Port 8080 to DVWA
```powershell
kubectl port-forward -n dvwa svc/dvwa-service 8080:80
```
- **Explanation:** Opens a secure local tunnel from `http://localhost:8080` directly to port `80` of `dvwa-service` inside the cluster without exposing DVWA on a public IP.

### Step 4: Initialize DVWA Database
1. Open `http://localhost:8080` in your browser.
2. Log in with default lab credentials (`admin` / `password`).
3. Click **Create / Reset Database** on `/setup.php` if prompted.
4. Log back in (`admin` / `password`) and set **DVWA Security** level to **Low** for the controlled demonstrations.

---

## 5. Troubleshooting

| Symptom | Likely Cause | Resolution |
| :--- | :--- | :--- |
| `failed to connect to the docker API at npipe:////./pipe/dockerDesktopLinuxEngine` | Docker Desktop is not running or still starting. | Launch **Docker Desktop**, wait until the whale icon stops animating / shows *Engine running*, then re-run `docker info`. |
| `ImagePullBackOff` or `ErrImagePull` | Slow or blocked network access to Docker Hub, or typo in image tag. | Run `kubectl describe pod -n dvwa` to inspect events; verify internet access and retry `kubectl rollout restart deployment/dvwa -n dvwa`. |
| Pod stays `0/1 Running` (`Readiness probe failed`) | Container is still booting Apache/MariaDB, or `/login.php` returned an unexpected status. | Wait 30 seconds and run `kubectl describe pod -n dvwa` and `kubectl logs -n dvwa -l app=dvwa`. |
| `localhost:8080` connection refused | `kubectl port-forward` is not running or exited. | Keep a dedicated PowerShell terminal running `kubectl port-forward -n dvwa svc/dvwa-service 8080:80`. |
| Port `8080` already in use | Another local service is bound to port `8080`. | Forward to another local port instead, e.g., `kubectl port-forward -n dvwa svc/dvwa-service 8888:80`, and browse `http://localhost:8888`. |
