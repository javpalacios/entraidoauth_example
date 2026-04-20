"""
=============================================================
 Entra ID OAuth2 PoC — FastAPI Backend
=============================================================

 This backend demonstrates how to:
   1. Fetch the JSON Web Key Set (JWKS) from Azure Entra ID.
   2. Validate a Bearer JWT access token (audience, issuer, expiry).
   3. Expose a protected endpoint that returns mock server data.

 Architecture:
   Flutter App  ──Bearer Token──►  FastAPI  ──JWKS──►  Entra ID
=============================================================
"""

from contextlib import asynccontextmanager
from typing import Any
import base64

import httpx
from fastapi import Depends, FastAPI, HTTPException, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from jose import JWTError, jwt
from pydantic_settings import BaseSettings


# ─────────────────────────────────────────────────────────────
# 1. SETTINGS — loaded from .env via pydantic-settings
# ─────────────────────────────────────────────────────────────
class Settings(BaseSettings):
    """
    Typed configuration pulled from environment variables / .env file.

    TENANT_ID    — Azure AD tenant identifier.
    API_AUDIENCE — The "aud" claim the API expects in incoming tokens.
                   Usually the App ID URI: api://<client-id>.
    """

    TENANT_ID: str
    API_AUDIENCE: str
    CLIENT_ID: str
    CLIENT_SECRET: str

    class Config:
        # pydantic-settings will auto-read a .env file in the CWD
        env_file = ".env"


# Instantiate settings once at module level
settings = Settings()

# ─────────────────────────────────────────────────────────────
# 2. ENTRA ID WELL-KNOWN URLS
# ─────────────────────────────────────────────────────────────
# The JWKS endpoint provides the public keys Entra ID uses to sign tokens.
# We use the v2.0 endpoint for modern OAuth2 / OIDC flows.
JWKS_URL = (
    f"https://login.microsoftonline.com/{settings.TENANT_ID}"
    f"/discovery/v2.0/keys"
)

# The expected issuer ("iss") claim in v2.0 tokens:
ISSUER = f"https://login.microsoftonline.com/{settings.TENANT_ID}/v2.0"


# ─────────────────────────────────────────────────────────────
# 3. JWKS CACHE — fetched once at startup, stored in app state
# ─────────────────────────────────────────────────────────────
# We cache the JWKS to avoid hitting Entra ID on every request.
# In production you would refresh this periodically.
jwks_cache: dict[str, Any] = {}


@asynccontextmanager
async def lifespan(app: FastAPI):
    """
    Fetch Entra ID JWKS keys when the server starts.
    This runs once before the application begins serving requests.
    """
    global jwks_cache
    async with httpx.AsyncClient() as client:
        response = await client.get(JWKS_URL)
        response.raise_for_status()
        jwks_cache = response.json()
        print(f"✅ Loaded {len(jwks_cache.get('keys', []))} keys from Entra ID JWKS")
    # ---------- app runs here ----------
    yield
    # ---------- shutdown cleanup -------


# ─────────────────────────────────────────────────────────────
# 4. FASTAPI APP
# ─────────────────────────────────────────────────────────────
app = FastAPI(
    title="Entra ID OAuth2 PoC API",
    description="Protected API that validates Entra ID JWT tokens",
    version="1.0.0",
    lifespan=lifespan,
)

# CORS — wide open for development.
# ⚠️  In production, restrict origins to your app domain.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


# ─────────────────────────────────────────────────────────────
# 5. JWT VALIDATION DEPENDENCY
# ─────────────────────────────────────────────────────────────
# FastAPI's Depends() system injects this into protected routes.

# Scheme extractor — reads "Authorization: Bearer <token>" header
bearer_scheme = HTTPBearer()


async def validate_token(
    credentials: HTTPAuthorizationCredentials = Depends(bearer_scheme),
) -> dict:
    """
    Validate the incoming JWT access token.

    Steps:
      a) Extract the token from the Authorization header.
      b) Read the unverified header to get the key ID ("kid").
      c) Find the matching public key in the cached JWKS.
      d) Decode & verify the token (signature, exp, aud, iss).
      e) Return the validated claims dict.
    """
    token = credentials.credentials

    # ── a) Read unverified header to find "kid" ──
    try:
        unverified_header = jwt.get_unverified_header(token)
    except JWTError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid token header",
        )

    # ── b) Find matching key in JWKS ──
    kid = unverified_header.get("kid")
    rsa_key: dict[str, str] = {}
    for key in jwks_cache.get("keys", []):
        if key["kid"] == kid:
            # Build the RSA public key dict expected by python-jose
            rsa_key = {
                "kty": key["kty"],
                "kid": key["kid"],
                "use": key["use"],
                "n": key["n"],
                "e": key["e"],
            }
            break

    if not rsa_key:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Unable to find matching key for kid: {kid}",
        )

    # ── c) Decode & verify the token ──
    try:
        # Entra ID sometimes strips the 'api://' prefix from the audience claim.
        valid_audiences = [
            settings.API_AUDIENCE,
            settings.API_AUDIENCE.replace("api://", ""),
        ]
        
        payload = jwt.decode(
            token,
            rsa_key,
            algorithms=["RS256"],
            options={"verify_aud": False}, # We verify manually to support lists properly
            issuer=ISSUER,
        )

        # Manual audience verification
        token_aud = payload.get("aud")
        if token_aud not in valid_audiences:
            raise jwt.JWTError("Invalid audience")
            
    except jwt.ExpiredSignatureError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token has expired",
        )
    except jwt.JWTClaimsError as e:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Invalid claims: {e}",
        )
    except JWTError as e:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Token validation failed: {e}",
        )

    return payload


# ─────────────────────────────────────────────────────────────
# 6. ENDPOINTS
# ─────────────────────────────────────────────────────────────


@app.get("/")
async def root():
    """
    Health check / root endpoint (unprotected).
    """
    return {"message": "Entra ID OAuth2 PoC API is running"}


@app.get("/server-info")
async def server_info(claims: dict = Depends(validate_token)):
    """
    Protected endpoint — only accessible with a valid Entra ID token.

    Returns mock server-side data along with basic info from the
    validated token to prove authentication worked end-to-end.
    """
    return {
        "source": "FastAPI Backend",
        "status": "Validated",
        "message": "🎉 Token validated successfully against Entra ID!",
        "validated_claims": {
            "sub": claims.get("sub"),
            "name": claims.get("name"),
            "scp": claims.get("scp"),
            "aud": claims.get("aud"),
        },
    }

@app.get("/graph-profile")
async def graph_profile(credentials: HTTPAuthorizationCredentials = Depends(bearer_scheme)):
    """
    On-Behalf-Of (OBO) Flow
    Exchanges the user's incoming access token for a Microsoft Graph token,
    then fetches the user's photo and profile data.
    """
    token = credentials.credentials
    
    # 1. OBO Token Exchange
    token_url = f"https://login.microsoftonline.com/{settings.TENANT_ID}/oauth2/v2.0/token"
    obo_data = {
        "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
        "client_id": settings.CLIENT_ID,
        "client_secret": settings.CLIENT_SECRET,
        "assertion": token,
        "scope": "https://graph.microsoft.com/User.Read",
        "requested_token_use": "on_behalf_of"
    }

    async with httpx.AsyncClient() as client:
        # Request the new token for Graph
        token_resp = await client.post(token_url, data=obo_data)
        if token_resp.status_code != 200:
            raise HTTPException(
                status_code=token_resp.status_code, 
                detail=f"OBO Exchange failed: {token_resp.text}"
            )
        
        graph_token = token_resp.json().get("access_token")
        graph_headers = {"Authorization": f"Bearer {graph_token}"}
        
        # 2. Fetch MS Graph /me Profile
        profile_resp = await client.get("https://graph.microsoft.com/v1.0/me", headers=graph_headers)
        profile_data = profile_resp.json() if profile_resp.status_code == 200 else {}
        
        # 3. Fetch MS Graph Photo
        photo_resp = await client.get("https://graph.microsoft.com/v1.0/me/photo/$value", headers=graph_headers)
        
        photo_b64 = None
        if photo_resp.status_code == 200:
            photo_b64 = base64.b64encode(photo_resp.content).decode("utf-8")
            
        return {
            "profile": profile_data,
            "photo_base64": photo_b64
        }
