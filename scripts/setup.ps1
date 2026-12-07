<#
.SYNOPSIS
    Verifies prerequisites and starts the local Minikube Kubernetes cluster using Docker.
.DESCRIPTION
    Checks for Docker, kubectl, and Minikube, confirms the Docker Engine daemon is running,
    and initializes a single-node Minikube cluster with the Docker driver.
#>

$ErrorActionPreference = "Stop"

Write-Host "=== AccuKnox Kubernetes Assessment: Environment Setup ===" -ForegroundColor Cyan

# 1. Check required CLI tools
$requiredTools = @("docker", "kubectl", "minikube")
foreach ($tool in $requiredTools) {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
        Write-Error "Required tool '$tool' was not found in PATH. Please see documentation/installation-guide.md."
    }
    Write-Host "[OK] Found $tool" -ForegroundColor Green
}

# 2. Verify Docker Desktop daemon is running
Write-Host "`nChecking Docker Engine connectivity..." -ForegroundColor Yellow
docker info --format "{{.ServerVersion}}" | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Error "Docker Engine is not reachable. Please start Docker Desktop and wait until it is running."
}
Write-Host "[OK] Docker Engine is running." -ForegroundColor Green

# 3. Check if Minikube is already running; otherwise start it with Docker driver
Write-Host "`nChecking Minikube cluster status..." -ForegroundColor Yellow
$minikubeStatus = minikube status --format "{{.Host}}" 2>$null
if ($minikubeStatus -eq "Running") {
    Write-Host "[OK] Minikube cluster is already running." -ForegroundColor Green
} else {
    Write-Host "Starting Minikube with --driver=docker..." -ForegroundColor Yellow
    minikube start --driver=docker
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Failed to start Minikube cluster."
    }
}

# 4. Verify kubectl connectivity
Write-Host "`nVerifying Kubernetes cluster connectivity..." -ForegroundColor Yellow
kubectl cluster-info
kubectl get nodes -o wide

Write-Host "`n[SUCCESS] Local Kubernetes environment is ready." -ForegroundColor Green
