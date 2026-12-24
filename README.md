# Room Expense & Rent Manager

Multi-user expense and rent ledger for a 6-member shared room (1 Manager + 5 roommates).

## Tech Stack
- **Backend:** Java 21 + Spring Boot 4.2.1 + Maven + Flyway + Spring Data JPA
- **Database:** PostgreSQL 18 (all money stored as `BIGINT` paise)
- **Frontend:** Flutter (Android + optional Web, planned in `mobile/`)

## Folder Structure
```text
RoomManager/
├── backend/                # Spring Boot REST API
│   └── src/main/
│       ├── java/com/roommanager/
│       │   ├── common/     # Shared API responses, errors, health check
│       │   └── ...         # Feature modules added step by step (room, ledger, expense, payment, auth)
│       └── resources/
│           ├── db/migration/           # Flyway SQL migrations
│           ├── application.yml         # Shared config
│           └── application-local.yml   # Local DB password (gitignored)
├── mobile/                 # Flutter client (initialized in frontend phase)
└── README.md
```

## Quick Start (Backend)

### 1. Create the database in PostgreSQL 18
In **pgAdmin 4** (or `psql`), create a database named `roommanager`:
```sql
CREATE DATABASE roommanager;
```

### 2. Configure your local password
Copy `backend/src/main/resources/application-local.yml.example` to `backend/src/main/resources/application-local.yml` and set your PostgreSQL `postgres` password.

### 3. Run the API
```powershell
cd backend
.\mvnw.cmd spring-boot:run
```
Test in your browser or Thunder Client:
- `GET http://localhost:8081/api/v1/health`

### 4. Run tests
```powershell
cd backend
.\mvnw.cmd test
```
