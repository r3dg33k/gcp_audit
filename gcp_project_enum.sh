#!/bin/bash

echo "[INFO] GCP Project Discovery Script"
echo "----------------------------------"

# -------- OPTION 1: JSON KEY FILE --------
read -p "Enter path to service account JSON (or press Enter to skip): " JSON_PATH

if [[ -n "$JSON_PATH" && -f "$JSON_PATH" ]]; then
  echo "[INFO] Parsing JSON key..."

  PROJECT_ID=$(jq -r '.project_id' "$JSON_PATH" 2>/dev/null)
  SA_EMAIL=$(jq -r '.client_email' "$JSON_PATH" 2>/dev/null)

  echo "[OK] Project ID (from JSON): $PROJECT_ID"
  echo "[OK] Service Account: $SA_EMAIL"

  echo "[INFO] Authenticating with JSON..."
  gcloud auth activate-service-account --key-file="$JSON_PATH" >/dev/null 2>&1
fi

# -------- OPTION 2: METADATA (VM) --------
echo ""
echo "[INFO] Checking if running inside GCP VM..."

METADATA_PROJECT=$(curl -s -H "Metadata-Flavor: Google" \
http://metadata.google.internal/computeMetadata/v1/project/project-id 2>/dev/null)

if [[ -n "$METADATA_PROJECT" ]]; then
  echo "[OK] Project ID (from VM metadata): $METADATA_PROJECT"

  SA_VM=$(curl -s -H "Metadata-Flavor: Google" \
  http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/email)

  echo "[OK] VM Service Account: $SA_VM"
else
  echo "[INFO] Not running inside a GCP VM (or metadata unavailable)"
fi

# -------- OPTION 3: ACCESS TOKEN (API) --------
echo ""
echo "[INFO] Checking access via API token..."

TOKEN=$(gcloud auth print-access-token 2>/dev/null)

if [[ -n "$TOKEN" ]]; then
  echo "[OK] Access token acquired"

  echo "[INFO] Fetching accessible projects..."
  PROJECTS=$(curl -s -H "Authorization: Bearer $TOKEN" \
  https://cloudresourcemanager.googleapis.com/v1/projects \
  | jq -r '.projects[].projectId' 2>/dev/null)

  if [[ -n "$PROJECTS" ]]; then
    echo "[RESULT] Accessible Projects:"
    echo "$PROJECTS"
  else
    echo "[WARN] No accessible projects or insufficient permissions"
  fi
else
  echo "[ERROR] No valid gcloud authentication found"
fi

# -------- EXTRA: CURRENT CONFIG --------
echo ""
echo "[INFO] Current gcloud context:"
gcloud config list --format="text(core.project,account)" 2>/dev/null

echo "----------------------------------"
echo "[DONE]"