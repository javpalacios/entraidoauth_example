# Flutter + FastAPI + Azure Entra ID (OAuth2 PKCE) Full-Stack Demo

This application is a complete technical Proof-of-Concept demonstrating how to integrate Microsoft Entra ID (Azure AD) using the **OAuth2 Authorization Code Flow with PKCE**. It features a modern Flutter cross-platform frontend and a fully integrated Python FastAPI backend.

The primary goal of this repository is to showcase advanced Authentication and Authorization patterns, specifically detailing the different points/channels from which user information can be successfully extracted and validated.

## 🌟 Information Extraction Showcase

The Flutter dashboard presents four distinct visual "Cards", each illustrating a dramatically different method of obtaining identity data:

### 1. Client Data (ID Token)
Information provided directly to the Flutter application at login via the OpenID Connect `id_token`. 
- **What it shows:** Basic profile details, exact timestamps, and Azure AD Security Groups.
- **Where it comes from:** Exists entirely in the Client (Frontend) immediately post-login.

### 2. Server Data (Protected API)
Data fetched securely from the FastAPI backend (`/server-info`).
- **What it shows:** Secure server response granting or denying access.
- **Where it comes from:** The backend cryptographically validates the `access_token` signature and Audience using the live Azure JWKS endpoints before executing the API logic.

### 3. JWT Decoded (Access Token Payload)
The raw, decoded payload of the API access token.
- **What it shows:** Vital underlying OAuth claims like `scp` (scopes), `aud` (audience), `iss`, and token lifetimes.
- **Where it comes from:** Decoded natively in the frontend to understand exactly what permissions Entra ID attached to the session.

### 4. Microsoft Graph (On-Behalf-Of Flow)
The most advanced architectural pattern demonstrated.
- **What it shows:** High-res Profile Picture and extended metadata (Job Title, Graph ID).
- **Where it comes from:** The Flutter app sends its *API access token* to FastAPI. The backend silently executes an **On-Behalf-Of (OBO)** flow, exchanging the API token with Entra ID to receive a secondary Graph-scoped token. FastAPI then acts as an intermediary, pulling the photos from Graph and safely delivering them to Flutter encoded in Base64.

## 🏗️ Architecture Stack

- **Frontend:** Flutter (`oauth2_client`, `provider`, `dotenv`)
  - Configured seamlessly for Android, iOS, Web (SPA), and Windows Desktop.
- **Backend:** Python FastAPI (`pydantic`, `python-jose`, `httpx`)
  - Containerized with Docker.

## 🚀 Getting Started

### 1. Azure AD Configuration
Create an App Registration in your Microsoft Entra ID Portal:
- Enable **Mobile and desktop applications** (redirect UIs: `org.YOURSCHEME.app://oauth2redirect` and `http://localhost`).
- Enable **Single-page application (SPA)** (redirect URI: `http://localhost:2121/oauth2.html` for local web testing).
- Add the `User.Read` permission to API Permissions.
- Create a **Client Secret** (required for the FastAPI OBO token exchange).

### 2. Environment Setup

* **Backend (`backend/.env`):**
  Requires your `TENANT_ID`, `CLIENT_ID`, `API_AUDIENCE`, and `CLIENT_SECRET`.
  *(Duplicate `backend/.env.template` and fill out)*

* **Frontend (`flutter_app/.env`):**
  Requires your `TENANT_ID`, `CLIENT_ID`, `API_SCOPE`, and Redirect URIs.
  *(Duplicate `flutter_app/.env.template` and fill out)*

### 3. Running the Stack

**Launch the Backend (Docker):**
```bash
cd backend
docker compose up --build
```

**Launch the Frontend (Flutter on Web via Edge):**
```bash
cd flutter_app
flutter pub get
flutter run -d edge --web-port=2121
```
*(For mobiles, remove the web-port argument and run against your emulator/device)*
