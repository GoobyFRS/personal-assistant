---
name: mojang-minecraft-api
description: Use when designing, implementing, debugging, or documenting integrations with Mojang's Minecraft Java Edition APIs, including player name and UUID lookup, profile and texture retrieval, authenticated Minecraft Services endpoints, and Java Edition friends or signaling features.
compatibility: Portable Agent Skill for GitHub Copilot, Claude Code, and other Agent Skills-compatible clients. Requires network access only when making live API requests.
metadata:
  author: personal-ai-toolkit
  version: "1.0.0"
  source: "https://minecraft.wiki/w/Mojang_API"
  source-checked: "2026-12-18"
---

# Mojang Minecraft API Skill

## Purpose

Help implement reliable integrations with Mojang's Minecraft Java Edition APIs. Use the Minecraft Wiki's Mojang API reference as the primary endpoint index, but verify endpoint details before relying on them because these APIs are not all part of one versioned, stable public contract.

This skill is about using the APIs, not automatically implementing Microsoft/Xbox/Minecraft authentication. Do not invent an authentication flow or request credentials unless the task actually requires an authenticated endpoint.

## Operating rules

1. **Identify the exact operation first.** Determine whether the task needs a public player lookup, a session profile, the currently authenticated player's own settings/profile, server-side session verification, or the experimental Friends/signaling system.
2. **Choose the narrowest endpoint.** Do not call an authenticated endpoint when a public endpoint supplies the required data. Do not fetch a full session profile merely to resolve a username if a lighter lookup endpoint is sufficient.
3. **Verify current endpoint details.** Before implementing an endpoint not already specified by the project, check the current [Mojang API reference](https://minecraft.wiki/w/Mojang_API). Confirm the host, method, path, authentication header, payload, response schema, status codes, and rate limits. Treat wiki documentation as a community-maintained reference, not a guarantee that Mojang provides a stable API contract.
4. **Keep hostnames and authentication scopes distinct.** `api.mojang.com`, `api.minecraftservices.com`, and `sessionserver.mojang.com` are different services. Never assume an access token is required or accepted just because another Mojang endpoint requires one.
5. **Respect the existing project.** Follow its language, HTTP client, async model, logging conventions, error types, tests, and configuration patterns. Do not add a dependency if the project's existing stack can do the job cleanly.
6. **Be conservative with rate limits.** Cache repeated lookups, batch names when possible, avoid polling, and use bounded backoff for HTTP 429. Do not launch parallel retries or retry a failed mutation blindly.
7. **Treat identity data as untrusted input.** Validate and URL-encode path parameters. Do not assume a supplied username, UUID, skin URL, cape URL, or API response is valid simply because it came from a user or remote service.
8. **Protect credentials and private data.** Never hardcode or commit access tokens, log authorization headers, or expose private keys returned by certificate endpoints. Keep authenticated requests server-side unless the application architecture explicitly and safely requires otherwise.
9. **Handle empty responses.** A successful HTTP 204 has no JSON body. A 304 is a cache-validation response, not an error. Do not call `.json()` before checking the status and whether a body exists.
10. **Do not invent undocumented behavior.** If the source does not establish a parameter, response field, rate limit, or permission requirement, say so and verify it rather than guessing.

## Service selection and endpoint guide

The endpoints below are an implementation guide based on the linked reference. Verify the live reference before shipping code, especially for authenticated, Friends, and signaling features.

### Public player and profile lookups

These lookups do not require a Minecraft access token according to the reference.

| Need | Method and endpoint | Notes |
|---|---|---|
| Username to UUID | `GET https://api.minecraftservices.com/minecraft/profile/lookup/name/{username}` | Returns `id` and case-correct `name`. The reference also lists `api.mojang.com/minecraft/profile/lookup/name/{username}` as an alternative. |
| Legacy username to UUID | `GET https://api.mojang.com/users/profiles/minecraft/{username}` | The reference notes this endpoint can occasionally return a misconfiguration-related 403. Prefer a listed lookup endpoint when appropriate; do not interpret every 403 as proof that the player does not exist. |
| UUID to current profile name | `GET https://api.minecraftservices.com/minecraft/profile/lookup/{uuid}` | Returns the profile identity fields. Normalize UUID formatting as required by the endpoint documentation. |
| Up to 10 usernames to UUIDs | `POST https://api.mojang.com/profiles/minecraft` | JSON array of 1–10 names. Alternative hosts are `api.minecraftservices.com/minecraft/profile/lookup/bulk/byname` and `api.mojang.com/minecraft/profile/lookup/bulk/byname`. Missing profiles are omitted from the response array; do not match results to inputs by array index. |
| Player session profile, including properties | `GET https://sessionserver.mojang.com/session/minecraft/profile/{uuid}` | UUID is supplied without hyphens in the documented route. Add `?unsigned=false` when signed texture properties are needed. The reference lists an approximate service limit of 400 requests per 10 seconds; endpoint-specific limits can change. |

A session profile may contain a `properties` array. The `textures` property's `value` is Base64-encoded JSON. Decode it only when skin/cape texture metadata is actually needed. When requesting `unsigned=false`, preserve and verify the accompanying signature using Mojang's published keys if authenticity matters; do not treat Base64 decoding as signature verification.

The profile lookup response's `id` is commonly represented as a 32-character hexadecimal UUID without hyphens. Convert to the application's UUID type at the boundary, and preserve the original value only when the API's wire format is needed.

### Authenticated Minecraft Services player endpoints

The reference places these routes under `https://api.minecraftservices.com` and specifies:

```http
Authorization: Bearer <Minecraft access token>
```

A missing or invalid token results in HTTP 401. Obtain tokens only through a separately documented and appropriate authentication flow. Do not ask a user to paste a token into source code or commit it to the repository.

| Need | Method and path | Notes |
|---|---|---|
| Get the authenticated player's profile, owned skins, and capes | `GET /minecraft/profile` | Returns the current profile and skin/cape collections. |
| Read player privileges/attributes | `GET /player/attributes` | Includes privilege settings such as online chat, multiplayer servers, Realms, and telemetry. |
| Update player attributes | `POST /player/attributes` | Verify the exact request schema and permitted changes before implementing. |
| Read blocked-player list | `GET /privacy/blocklist` | Returns blocked profile UUIDs. Treat the result as private account data. |
| Obtain player signing keypair/certificates | `POST /player/certificates` | Response includes a private key. Keep it secret, use secure storage, and never log or commit it. |
| Get name-change information | `GET /minecraft/profile/namechange` | Returns fields such as `changedAt`, `createdAt`, and `nameChangeAllowed`. |
| Check a gift code | `GET /productvoucher/giftcode` | The reference describes status-based validity (200/204 valid, 404 invalid); verify required query parameters from the current reference before calling. |
| Check username availability | `GET /minecraft/profile/name/{name}/available` | The reference lists a per-account limit of 20 requests per 5 minutes. Avoid repeated availability polling. |

Some responses may contain optional fields such as `legacy` or `demo`. Treat them as optional rather than requiring them in a model.

### Java Edition Friends and presence features

The linked reference describes the Friends API as introduced in Java Edition 26.2 Snapshot 7 and warns that the API/client behavior is unstable and likely to change. Treat it as **experimental**: implement only when specifically requested, isolate it behind an adapter, and keep endpoint schemas easy to update.

The reference lists these Minecraft Services routes:

| Need | Method and path | Notes |
|---|---|---|
| Read friends and friend requests | `GET /friends` | Response includes `friends`, `incomingRequests`, `outgoingRequests`, and `empty`. Supports `ETag` and conditional `If-None-Match`; handle HTTP 304. |
| Add/remove a friend or process a request | `PUT /friends` | JSON payload uses `updateType` (`ADD` or `REMOVE`) and a `name` and/or `profileId`. If both are present, `profileId` takes precedence. Confirm the exact error schema against the live reference. |
| Publish presence / invite information | `POST /presence` | This is stateful account behavior. Do not send updates unless explicitly required by the feature. Verify allowed status values and payload semantics first. |

The reference describes the Friends REST endpoints as using the Minecraft access token. It separately specifies `x-mojangauth` for the signaling service. Do not confuse those header conventions.

### Signaling and peer-to-peer features

Only work on this area when the request explicitly concerns the Java Edition friend-join/WebRTC signaling flow. It is substantially more complex than player lookup.

The reference describes:

- A configuration request at `GET /api/v1.0/configuration/java` on a signaling service host, authenticated with `x-mojangauth`.
- A dynamically returned `result.signalingUri`; do not hardcode region-specific WebSocket hosts.
- A WebSocket endpoint built from the returned URI, using `/ws/v1.0/messaging/connect/java`.
- `Session-Id` and `Request-Id` headers, JSON-RPC 2.0 text messages, ping/pong behavior, reconnect handling, and WebRTC signaling.

Do not implement this flow from a short summary. Consult the current page's complete signaling and protocol sections, validate the current message schemas, and add focused integration tests. The reference notes that the staging signaling URL may not work; do not assume staging is available.

### Session join verification and public keys

For a Minecraft server authentication task, distinguish these from ordinary profile lookups:

- `POST https://sessionserver.mojang.com/session/minecraft/join` is used by a client to join an authenticated server session.
- `GET https://sessionserver.mojang.com/session/minecraft/hasJoined` is used by a server to verify a joining player's session. Confirm required query parameters and server-hash computation from the current protocol documentation before implementing.
- `GET https://api.minecraftservices.com/publickeys` returns public keys used to verify signed profile properties, player certificates, and authentication tokens, according to the reference.

Do not treat a successful username-to-UUID lookup as proof that a connecting player owns or has authenticated a Minecraft account. Use the correct session-verification flow for server authentication.

## HTTP behavior and resilience

### Request construction

- Use HTTPS.
- Send `Accept: application/json` when expecting JSON.
- For requests with a JSON body, send `Content-Type: application/json` and serialize valid JSON. The reference says missing/wrong content type can produce HTTP 415 and invalid JSON can produce HTTP 400.
- Use explicit connection and read timeouts. Never allow an API call to hang indefinitely.
- URL-encode usernames and other path segments. Do not concatenate raw untrusted input into a URL.
- Use a descriptive, honest `User-Agent` where the HTTP client supports it. Do not impersonate the Minecraft client.

### Status handling

| Status | Handling guidance |
|---|---|
| `200` / other `2xx` | Success. Parse the documented response shape. |
| `204` | Success with no response body. Return an explicit empty/no-content result. |
| `304` | Cached resource is unchanged. Reuse the cached representation when using ETags. |
| `400` | Invalid input or payload. Surface a useful validation error; do not retry unchanged input. |
| `401` | Missing, expired, or invalid authentication. Do not retry with the same token indefinitely. |
| `403` | Forbidden or endpoint-specific access issue. Do not automatically classify as "player not found"; the legacy name lookup endpoint is specifically noted as occasionally returning misconfiguration-related 403s. |
| `404` | Interpret per endpoint. It can mean a missing profile, invalid gift code, or unavailable route. |
| `405` / `415` | Wrong HTTP method or content type. Correct the request rather than retrying. |
| `429` | Rate limited. Stop issuing requests, honor `Retry-After` if present, and apply bounded exponential backoff with jitter. |
| `5xx` | Temporary service failure may be retryable for idempotent reads, using a small bounded retry budget. Avoid blindly retrying mutations. |

For error responses, the reference describes a JSON object that may contain `error`, `errorMessage`, and `cause`. Parse defensively: some error responses may be empty or non-JSON. Preserve the HTTP status in the application's error type.

### Rate limits and caching

The linked reference states that most of the API has a per-IP limit of approximately **200 requests per 2 minutes**. For IPv6, the bucket is based on the `/56` subnet. Some endpoints have different limits, including the name-availability and session-profile endpoints listed above. These values are reference observations, not a service-level guarantee; re-check before high-volume use.

- Prefer the batch username lookup endpoint for lists, in batches of at most 10.
- Cache stable identity lookups and session profile data with a deliberate TTL appropriate to the feature.
- For `/friends`, retain the returned `ETag` and send it as `If-None-Match` on a later request; handle 304 without trying to parse JSON.
- Do not poll for username availability or player state at a high frequency.
- Implement one shared rate-limit strategy per service/IP where practical, rather than allowing every worker to retry independently.
- Use bounded retries with jitter. Never retry continuously or increase concurrency in response to 429s.

The reference also describes possible temporary account suspensions after high volumes of erroneous requests, while noting that exact behavior is unknown. Treat this as a caution, not a confirmed suspension rule: avoid request storms and repeated invalid operations.

## Python implementation pattern

When the project uses Python and `requests` is already an accepted dependency, use a small shared HTTP layer rather than scattering raw calls throughout the codebase. Adapt names, logging, exceptions, and dependency choices to the existing project.

```python
from urllib.parse import quote

import requests


class MojangApiError(RuntimeError):
    def __init__(self, status_code: int, message: str):
        super().__init__(message)
        self.status_code = status_code


def lookup_player_by_name(username: str) -> dict | None:
    """Return the public Minecraft profile for a name, or None if not found."""
    if not isinstance(username, str) or not username.strip():
        raise ValueError("username must be a non-empty string")

    encoded_name = quote(username.strip(), safe="")
    url = (
        "https://api.minecraftservices.com/"
        f"minecraft/profile/lookup/name/{encoded_name}"
    )

    response = requests.get(
        url,
        headers={"Accept": "application/json"},
        timeout=(3.05, 10),
    )

    # Check no-content/not-found before attempting to decode JSON.
    if response.status_code in (204, 404):
        return None

    if not response.ok:
        message = f"Mojang API request failed with HTTP {response.status_code}"
        try:
            payload = response.json()
        except ValueError:
            payload = {}
        if isinstance(payload, dict):
            detail = payload.get("errorMessage") or payload.get("error")
            if isinstance(detail, str) and detail:
                message = f"{message}: {detail}"
        raise MojangApiError(response.status_code, message)

    try:
        payload = response.json()
    except ValueError as exc:
        raise MojangApiError(response.status_code, "Mojang API returned invalid JSON") from exc

    if not isinstance(payload, dict) or not isinstance(payload.get("id"), str):
        raise MojangApiError(response.status_code, "Mojang API returned an unexpected profile shape")

    return payload
```

Do not copy this helper blindly into a project. Add retry/backoff, shared sessions, logging redaction, tests, or async support only in the way that fits the project's architecture. In particular, do not add automatic retries for all HTTP errors.

## Common mistakes to avoid

- Treating every Mojang-related endpoint as unauthenticated.
- Sending `Bearer` authentication to signaling endpoints that document `x-mojangauth`, or using `x-mojangauth` for unrelated REST endpoints.
- Assuming a 204 response contains JSON or treating it as a failure.
- Assuming every requested name appears in a batch response, or pairing results to inputs by array position.
- Assuming UUIDs always arrive hyphenated.
- Assuming a Base64-decoded texture property is cryptographically verified.
- Treating a public profile lookup as authentication or ownership verification.
- Hardcoding signaling-region hosts rather than using the dynamically returned `signalingUri`.
- Repeatedly retrying 429, 403, or malformed requests.
- Trusting historical tutorials that use removed endpoints or obsolete parameters.

## Removed or obsolete API behavior

Do not implement these based on old tutorials:

- The UUID lookup `at` timestamp parameter is no longer supported; the reference says it was removed in November 2020.
- The old username-history endpoint `https://api.mojang.com/user/profiles/<UUID>/names` was removed in September 2022.
- `https://status.mojang.com/check` was removed in October 2021.
- `https://api.mojang.com/orders/statistics` was removed in May 2022.

When encountering another legacy path in existing code, verify it against the current reference and replace it only after confirming the intended behavior and response contract.

## Testing expectations

When implementing an integration:

1. Unit-test URL construction, input encoding, UUID normalization, empty responses, and error mapping without making live requests.
2. Mock responses for at least: valid JSON success, 204, 304 where applicable, 400, 401, 403, 404, 429, 5xx, and malformed JSON.
3. Test that batch lookups tolerate missing profiles and do not rely on response order.
4. Test that tokens, private keys, and sensitive response bodies are redacted from logs.
5. Keep live API tests opt-in, low-volume, and clearly separated from deterministic unit tests.
6. Do not use real user credentials or mutate a real account in automated tests.

## Source and freshness

Primary reference: [Minecraft Wiki — Mojang API](https://minecraft.wiki/w/Mojang_API).

The endpoint summary in this skill was checked on 2026-12-18. The wiki is community-maintained and may change; re-check it and any relevant Minecraft protocol documentation before implementing or relying on an endpoint. For uncertain or undocumented behavior, explicitly state the uncertainty in implementation notes and tests.
