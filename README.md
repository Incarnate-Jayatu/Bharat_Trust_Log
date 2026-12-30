# Bharat Trust Log

A tamper-evident transparency log for government records, built by team **IMPERIUM** (DES Pune University) for Incursion 2027, Glass Wall (GovTech) track, problem GW-4.

All data is synthetic. This is a prototype, not an official government service.

## The problem

Someone with access to a department database (a clerk, a contractor, an attacker) can edit, backdate or delete a certificate, and the citizen has no way to prove it happened.

Bharat Trust Log records a SHA-256 hash of every issue, correction and revocation in an append-only Merkle tree, modelled on Certificate Transparency (RFC 6962). The department's row can then be compared with what was logged.

It does not stop tampering, and it cannot tell whether the data was true when issued. It makes later changes detectable, within the limits listed below.

## Quick start

You need JDK 21+ and Maven 3.9+. Run these from the project root, because `public/` and `data/` are resolved from the working directory.

```bash
mvn clean package
java -jar target/bharat-trust-log-1.0.0.jar
```

Open http://localhost:8080. To use another port:

```bash
java -Dserver.port=9090 -jar target/bharat-trust-log-1.0.0.jar
```

(The startup message still says 8080.)

The first run creates:

- `data/bharat-trust-log.db`, with 24 synthetic records, one correction (`BTL-0003`) and one revocation (`BTL-0006`)
- `data/bharat-trust-log.db.keys/`, with the Ed25519 keys for the log and each department

To reset, stop the server and delete `data/`. Do this once if the folder was created by an older version, which did not save its keys. **Never commit `data/`**: it holds private keys.

## Features

| Screen | What you can do |
|---|---|
| Home | See counts, the latest signed checkpoint and recent events |
| Department desk | Register, search, correct and revoke records; get receipts |
| Check a document | Verify a record by ID |
| Public log | Browse the latest 100 log entries |
| Monitor | Reconcile department records against the log |
| Tamper test | Simulate six insider attacks |

## Demo script

1. Open **Department desk** and register a record. Note its ID.
2. Open **Check a document** and enter the ID. It should show `VERIFIED`.
3. Return to the desk and revoke it. Check again: it shows `REVOKED`, with its history.
4. Open **Tamper test** and run each attack. Changes are rolled back afterwards.
5. For a real edit outside the app, run this from the project root:

```bash
python3 -c "import sqlite3; c=sqlite3.connect('data/bharat-trust-log.db'); c.execute(\"UPDATE documents SET subject_name='Someone Else' WHERE id='BTL-0001'\"); c.commit()"
```

Check `BTL-0001`: it should show `TAMPERED`. Run **Monitor** to see the evidence. Delete `data/` to reset.

Note: the desk's **Correct record** button takes the new name from the registration form's name field. Fill that in first.

## How it works

```
issue / correct / revoke
        |
        v
record data --> canonical JSON --> SHA-256 --> department signature
                                      |
                                      v
                          Merkle log --> signed checkpoint
                                      |
        verify / monitor: recompute and compare
```

- **Record hash:** SHA-256 of the record as JSON with sorted top-level keys.
- **Leaf hash:** `SHA-256(0x00 || recordHash)`.
- **Node hash:** `SHA-256(0x01 || left || right)`.
- **Checkpoint:** Ed25519 signature over `BTL-GOV|treeSize|merkleRoot|timestamp`.
- **Corrections:** a new version that stores the previous hash and appends a new leaf.
- **Revocations:** a new leaf for the revocation event. The record cannot be corrected afterwards.

The monitor checks the checkpoint signature and root, leaf order and digests, record hashes, issue timestamps, missing rows, and whether each row's name, category, status and hash agree with its latest logged version.

### Database tables

| Table | Holds |
|---|---|
| `departments` | The four departments: `REV`, `MUN`, `EDU`, `RTI` |
| `documents` | Current record data, including holder name and any uploaded PDF |
| `document_versions` | History with previous hashes and reasons |
| `transparency_leaves` | The log |
| `signed_checkpoints` | Signed tree heads |
| `audit_events` | Activity history |
| `monitor_alerts` | Results of the last scan |

## API

| Method | Path | Purpose |
|---|---|---|
| GET | `/api/stats` | Counts |
| GET | `/api/documents` | All records |
| GET | `/api/document/{id}` | One record with history |
| POST | `/api/issue` | Register a record |
| POST | `/api/correct` | `documentId`, `reason`, `changes` |
| POST | `/api/revoke` | `documentId`, `reason` |
| POST | `/api/verify` | `documentId` |
| GET | `/api/proof/{id}` | Inclusion proof |
| GET | `/api/receipt/{id}` | Hash, signature, proof and checkpoint |
| GET | `/api/checkpoint` | Latest checkpoint |
| GET | `/api/leaves` | Latest 100 leaves |
| GET | `/api/audit` | Latest 50 events |
| GET | `/api/monitor` | Run a scan |
| POST | `/api/attack` | `type`: `database`, `deletion`, `backdating`, `ledger`, `reorder`, `split-view` |
| GET | `/api/qr?data=...` | QR code as PNG |

```bash
curl -X POST http://localhost:8080/api/issue \
  -d '{"department":"REV","category":"Income Certificate","holder":"Synthetic Citizen"}'

curl -X POST http://localhost:8080/api/verify -d '{"documentId":"BTL-0001"}'
```

## Project layout

```
src/main/java/gov/bharat/trustlog/
  App.java         HTTP server and API
  DataStore.java   storage, log, monitor, attack simulator
  MerkleTree.java  tree and inclusion proofs
  Crypto.java      hashing and signatures
src/test/java/     unit tests
public/            index.html, app.js, style.css
pom.xml            build and dependencies
```

Dependencies: SQLite JDBC, Jackson, ZXing and JUnit 5 (tests).

## Tests

```bash
mvn test
```

The six tests cover signing, Merkle roots and inclusion proofs, persistence, and detection plus rollback for the attack scenarios.

## Limitations

**Security**

- The API has no login. Anyone who can reach the port can issue, revoke or read records. Run it only on a trusted machine and network.
- Private keys are unencrypted files. A real system needs an HSM or key management service.
- Checkpoints, log and records share one database, and the monitor runs in the same process. Someone with the database and keys could rewrite history consistently.
- `/api/verify` does not check the department signature.
- The API returns holder data. Only the log entries are hash-based, so "no personal data in the log" does not mean the app holds none.

**Not built yet**

- Offline verification. Receipts contain a proof, but there is no offline verifier, and uploading a receipt only looks up its ID online.
- Consistency proofs and external witnesses. The split-view attack is a simulation.
- Scanning a QR from a phone. The link points to the address you opened the app on, such as `localhost`.
- W3C Verifiable Credential receipts, key rotation, C++ batch hashing, Hindi and Marathi.
- Benchmarks at 100,000 records. Each verification currently rescans the database.

## Roadmap

1. Offline verifier for printed QR codes
2. Consistency proofs, with checkpoints held by an independent monitor
3. Authentication and protected keys
4. Incremental Merkle tree and a 100k benchmark
5. Hindi and Marathi interface

## References

- [RFC 6962: Certificate Transparency](https://datatracker.ietf.org/doc/html/rfc6962)
- [RFC 9162: Certificate Transparency 2.0](https://datatracker.ietf.org/doc/html/rfc9162)
- [W3C Verifiable Credentials Data Model](https://www.w3.org/TR/vc-data-model/)
