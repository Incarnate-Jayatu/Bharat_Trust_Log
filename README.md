# Bharat Trust Log

### Tamper-Evident Public Record Infrastructure

**Built by Team IMPERIUM · DES Pune University · Incursion 2027 · Glass Wall (GovTech), Problem GW-4**

> **Prototype notice:** Bharat Trust Log is an experimental prototype, not an official government service. It uses synthetic/demo records only. Do not upload real citizen information or rely on it for legal or administrative decisions.

Bharat Trust Log explores how cryptographic integrity checks and an append-only transparency log can make later changes to public records detectable and auditable.

---

## Contents

- [The problem](#the-problem)
- [Our approach](#our-approach)
- [Features](#features)
- [How the cryptography works](#how-the-cryptography-works)
- [Technology stack](#technology-stack)
- [Run locally](#run-locally)
- [Deploy on Render](#deploy-on-render)
- [Render free-tier sleep and data limitations](#render-free-tier-sleep-and-data-limitations)
- [Demo walkthrough](#demo-walkthrough)
- [API reference](#api-reference)
- [Project structure](#project-structure)
- [Tests](#tests)
- [Security considerations and limitations](#security-considerations-and-limitations)
- [Roadmap](#roadmap)
- [References](#references)

## The problem

A person with access to a department database could potentially edit, backdate, or delete a certificate. If there is no independently verifiable history, a citizen may have no practical way to establish that a record changed after it was issued.

Bharat Trust Log records a SHA-256 fingerprint for each issue, correction, and revocation event in an append-only Merkle tree. The current department record can then be checked against the cryptographic history.

**The system does not prevent every form of tampering, prove that the original information was truthful, or replace a trusted government identity and records system.** Its prototype goal is to make certain later changes detectable and provide an auditable trail within the stated limitations.

## Our approach

1. A department registers, corrects, or revokes a synthetic document record.
2. The application creates a canonical representation of the record and calculates its SHA-256 hash.
3. The event is appended to the transparency log, which is represented as a Merkle tree.
4. The application produces signed checkpoints using Ed25519.
5. A citizen can check a document ID, while the monitor compares stored records with the logged history and reports inconsistencies.

## Features

| Module | Implemented functionality |
|---|---|
| **Home** | Overview counts, latest signed checkpoint, and recent activity. |
| **Department Desk** | Register, search, correct, and revoke synthetic records; view receipts. |
| **Check a Document** | Verify a record by document ID and view its status and version history. |
| **Public Log** | Browse recent transparency-log entries. |
| **Monitor** | Reconcile department records with the transparency log and inspect integrity alerts. |
| **Tamper Test** | Run six simulated insider-attack scenarios; the simulator rolls back the simulated record changes after the test. |
| **Verification receipts** | Generate receipt data containing hashes, signatures, Merkle proof information, and checkpoint details; QR code generation is also available. |

### Simulated attack scenarios

- Database record modification
- Record deletion
- Backdated issuance
- Ledger manipulation
- Ledger reordering
- Split-view simulation

These are controlled demonstrations in a prototype environment, not a claim of protection against every real-world attack.

## How the cryptography works

```text
Issue / Correct / Revoke
          |
          v
  Record data (canonical JSON)
          |
          v
       SHA-256  <--- Department signature
          |
          v
   Append to Merkle log
          |
          v
   Signed checkpoint (Ed25519)
          |
          v
 Verify / Monitor: recompute and compare
```

- **Record hash:** SHA-256 of the record represented as JSON with sorted top-level keys.
- **Leaf hash:** `SHA-256(0x00 || recordHash)`.
- **Node hash:** `SHA-256(0x01 || left || right)`.
- **Checkpoint signature:** Ed25519 signature over `BTL-GOV|treeSize|merkleRoot|timestamp`.
- **Corrections:** create a new version, retain the previous hash and append a new log leaf.
- **Revocations:** append a revocation event as a new leaf. A revoked record cannot be corrected afterwards in the current implementation.

The monitor checks the checkpoint signature and root, leaf order and digests, record hashes, issue timestamps, missing rows, and whether the current row's name, category, status, and hash match its latest logged version.

### Main database tables

| Table | Purpose |
|---|---|
| `departments` | Demo departments: `REV`, `MUN`, `EDU`, and `RTI`. |
| `documents` | Current record data, including holder name and any uploaded PDF metadata/content handled by the app. |
| `document_versions` | Version history, previous hashes, and correction reasons. |
| `transparency_leaves` | Append-only transparency-log entries. |
| `signed_checkpoints` | Signed Merkle tree checkpoints. |
| `audit_events` | Application activity history. |
| `monitor_alerts` | Results from integrity scans. |

## Technology stack

- **Language/runtime:** Java 21
- **Backend:** Java's built-in `HttpServer` and REST-style HTTP endpoints
- **Frontend:** HTML5, CSS3, vanilla JavaScript
- **Database:** SQLite with SQLite JDBC
- **JSON:** Jackson Databind
- **Cryptography:** Java security APIs, SHA-256, Ed25519
- **Data structure:** Merkle tree and inclusion proofs
- **QR generation:** ZXing
- **Build:** Maven 3.9+
- **Testing:** JUnit 5
- **Containerization:** Docker
- **Hosting used by the project:** Vercel for the public website link; Render can be used to host the Java web service/API when configured for the deployment architecture.

## Run locally

### Prerequisites

- JDK 21 or later
- Maven 3.9 or later
- Git (optional, for cloning)

### 1. Clone the repository

```bash
git clone <YOUR_GITHUB_REPOSITORY_URL>
cd Bharat_Trust_Log
```

### 2. Build the application

```bash
mvn clean package
```

### 3. Start the server

```bash
java -jar target/bharat-trust-log-1.0.0.jar
```

Open **http://localhost:8080** in your browser.

To use a different port:

```bash
java -Dserver.port=9090 -jar target/bharat-trust-log-1.0.0.jar
```

The application serves the frontend from `public/` and the API from the same Java server. Run commands from the project root because the application resolves `public/` and `data/` relative to the working directory.

### First-run data

On first startup, the application initializes `data/bharat-trust-log.db` with synthetic demo records, including a correction (`BTL-0003`) and a revocation (`BTL-0006`). It also creates `data/bharat-trust-log.db.keys/` containing the Ed25519 keys used by the log and demo departments.

To reset the local demo database, stop the server and delete the `data/` directory. The app will initialize demo data and keys again on the next start.

**Never commit the `data/` directory or private keys to Git.** The repository's `.gitignore` excludes it.

## Deploy on Render

The repository includes a `Dockerfile` configured to build the Maven project and start the Java application using Render's `PORT` environment variable.

### Create the Render web service

1. Push the project to a GitHub repository.
2. Sign in to [Render](https://render.com/) and choose **New → Web Service**.
3. Connect the GitHub repository containing this project.
4. Select **Docker** as the runtime/environment so Render builds from the repository's `Dockerfile`.
5. Set the service's root directory to the folder containing the `Dockerfile` (for this repository layout, normally the repository root).
6. Choose the desired instance plan. The Free plan is suitable for demos and evaluation, but has the sleep and ephemeral-storage limitations described below.
7. Create the service and wait for the Docker build and deployment to finish.
8. Open the generated `onrender.com` URL and test the application.

The included Dockerfile runs the equivalent of:

```dockerfile
FROM maven:3.9-eclipse-temurin-21
WORKDIR /app
COPY . .
RUN mvn -q clean package
CMD ["sh", "-c", "mkdir -p data && java -Dserver.port=${PORT:-8080} -jar target/bharat-trust-log-1.0.0.jar"]
```

Render provides the `PORT` environment variable for web services. The Dockerfile passes it to the Java server as `server.port`; do not hard-code a separate public port in the Render dashboard.

> **Frontend/API routing note:** The Java application serves both `public/` and `/api/...` from one origin. If you deploy the frontend separately as a Vercel static site and the Java backend on Render, the frontend must be configured to send API requests to the Render service URL, and the backend must be configured to allow the frontend origin through CORS. The current Java server code in this repository does not include CORS handling or a configurable frontend API base URL by default. A separate Vercel frontend deployment therefore needs that integration work; simply deploying the Java service on Render does not automatically connect it to the Vercel site.

## Render free-tier sleep and data limitations

**Render Free web services spin down after 15 consecutive minutes without inbound traffic.** Inbound HTTP requests and qualifying WebSocket messages count as traffic.

- After 15 minutes of inactivity, the free web service is stopped to conserve resources.
- When a visitor makes the next request, Render starts the service again.
- Waking up typically takes **about one minute**. The first visitor may see a loading screen or experience a slower initial response; later requests should be faster while the service remains active.
- Paid Render web-service instances do not spin down due to inactivity.

### Important: SQLite data on Render Free is temporary

Render Free web services have an ephemeral filesystem. Files written by the application can be lost when the service restarts, redeploys, or spins down. This matters to Bharat Trust Log because the current prototype stores its SQLite database and generated Ed25519 key files under the local `data/` directory.

Consequently, **records, log entries, and locally generated keys must be treated as disposable demo data on a Render Free deployment**. A restart or spin-down can cause the application to initialize a fresh demo database. Do not use this deployment mode for real records or persistent data.

For a more durable deployment, move the database to a managed persistent database (for example, PostgreSQL with the required application changes) and use a secure persistent key-management solution. Render persistent disks are not available on Free web services. See Render's official documentation for current plan limits:

- [Render: Free instance limitations](https://render.com/docs/free)
- [Render: Do Render apps sleep or have cold starts?](https://render.com/articles/do-render-apps-sleep-or-have-cold-starts)

## Demo walkthrough

A simple walkthrough of the working prototype can follow this sequence:

1. Open **Department Desk** and register a synthetic record. Note its document ID.
2. Open **Check a Document** and enter that ID. Confirm the returned status.
3. Return to the desk and correct or revoke the record, then check its updated status and history.
4. Open **Public Log** and inspect the latest transparency entries.
5. Open **Monitor** and run an integrity scan.
6. Open **Tamper Test**, run the available attack simulations, and inspect the resulting alerts. The simulator rolls back its simulated record changes after each test.

For an external database-edit demonstration in a local environment, run the following from the project root while the app is stopped or after making a backup:

```bash
python3 -c "import sqlite3; c=sqlite3.connect('data/bharat-trust-log.db'); c.execute(\"UPDATE documents SET subject_name='Someone Else' WHERE id='BTL-0001'\"); c.commit()"
```

Restart/check the app, verify `BTL-0001`, and run **Monitor** to inspect the evidence. Delete `data/` to reset the local demo. Use synthetic records only.

**Demo note:** The Department Desk's **Correct record** action takes the new name from the registration form's name field; fill that field before submitting a correction.

## API reference

All endpoints are served by the Java application. JSON request bodies are used for the POST endpoints listed below.

| Method | Endpoint | Purpose |
|---|---|---|
| `GET` | `/api/stats` | Dashboard counts. |
| `GET` | `/api/documents` | List records. |
| `GET` | `/api/document/{id}` | Fetch a record and its history. |
| `POST` | `/api/issue` | Register a record. |
| `POST` | `/api/correct` | Correct a record using `documentId`, `reason`, and `changes`. |
| `POST` | `/api/revoke` | Revoke a record using `documentId` and `reason`. |
| `POST` | `/api/verify` | Verify a record using `documentId`. |
| `GET` | `/api/proof/{id}` | Retrieve Merkle inclusion proof information. |
| `GET` | `/api/receipt/{id}` | Retrieve receipt details, signature, proof, and checkpoint. |
| `GET` | `/api/checkpoint` | Retrieve the latest checkpoint. |
| `GET` | `/api/leaves` | Retrieve the latest 100 transparency-log leaves. |
| `GET` | `/api/audit` | Retrieve the latest 50 audit events. |
| `GET` | `/api/monitor` | Run an integrity scan. |
| `POST` | `/api/attack` | Run an attack simulation; `type` can be `database`, `deletion`, `backdating`, `ledger`, `reorder`, or `split-view`. |
| `GET` | `/api/qr?data=...` | Generate a QR code PNG for the supplied data. |

### Example requests

Register a synthetic record:

```bash
curl -X POST http://localhost:8080/api/issue \
  -H 'Content-Type: application/json' \
  -d '{"department":"REV","category":"Income Certificate","holder":"Synthetic Citizen"}'
```

Verify a record:

```bash
curl -X POST http://localhost:8080/api/verify \
  -H 'Content-Type: application/json' \
  -d '{"documentId":"BTL-0001"}'
```

## Project structure

```text
Bharat_Trust_Log/
├── Dockerfile
├── pom.xml
├── README.md
├── public/
│   ├── index.html
│   ├── app.js
│   ├── style.css
│   ├── favicon.ico
│   └── bharat-trust-log-favicon.png
└── src/
    ├── main/java/gov/bharat/trustlog/
    │   ├── App.java          # HTTP server, static files, and API routes
    │   ├── DataStore.java    # SQLite storage, log, monitor, and simulator
    │   ├── MerkleTree.java   # Merkle tree and inclusion proofs
    │   └── Crypto.java       # Hashing and digital signatures
    └── test/java/gov/bharat/trustlog/
        └── CryptoAndMerkleTest.java
```

Key Maven dependencies: SQLite JDBC, Jackson Databind, ZXing, and JUnit 5 for tests.

## Tests

Run the test suite with:

```bash
mvn test
```

The current tests cover cryptographic signing, Merkle roots and inclusion proofs, persistence, and detection/rollback behavior for simulated attack scenarios.

## Security considerations and limitations

This is a learning and demonstration prototype. Important limitations include:

- **No authentication or authorization:** anyone who can reach the API can currently issue, revoke, or read records. Do not expose it for real-world use.
- **Local private-key files:** keys are stored as unencrypted files. A real deployment needs a hardened key-management system or HSM, access controls, rotation, and recovery procedures.
- **Shared trust boundary:** records, log, checkpoints, and monitor run in the same application/database. An attacker controlling the database and keys could potentially rewrite the history consistently.
- **Verification scope:** the current `/api/verify` endpoint does not verify the department signature.
- **Personal data:** the API returns holder information. Hashing log entries does not mean the application itself stores no personal data. This prototype uses synthetic data only.
- **Offline verification is incomplete:** receipts contain proof material, but there is no complete independent offline verifier. Receipt upload currently performs an online ID lookup.
- **External witnesses and consistency proofs are not implemented:** split-view behavior is demonstrated as a simulation.
- **QR scanning workflow is incomplete:** generated QR links depend on the address used to access the application; a localhost-generated link is not automatically publicly accessible.
- **Scale testing is incomplete:** no 100,000-record benchmark has been completed; verification currently rescans database state.
- **Render Free storage is ephemeral:** local SQLite data and keys may disappear on restart, redeploy, or spin-down, as explained above.

## Roadmap

1. Complete an independent offline verifier for printed QR receipts.
2. Add consistency proofs and independent checkpoint witnesses.
3. Implement authentication, authorization, secure key storage, and key rotation.
4. Introduce an incremental Merkle tree and benchmark larger datasets.
5. Add Hindi and Marathi language support.
6. Move from local SQLite storage to a durable managed database for hosted deployments.

## References

- [RFC 6962 – Certificate Transparency](https://datatracker.ietf.org/doc/html/rfc6962)
- [RFC 9162 – Certificate Transparency Version 2.0](https://datatracker.ietf.org/doc/html/rfc9162)
- [W3C Verifiable Credentials Data Model](https://www.w3.org/TR/vc-data-model/)
- [Render – Free instance limitations](https://render.com/docs/free)
- [Render – Free services and cold starts](https://render.com/articles/do-render-apps-sleep-or-have-cold-starts)

---

**Bharat Trust Log · Team IMPERIUM · DES Pune University**
