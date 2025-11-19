# Chat System API

Simple Rails API that manages client applications and exposes two endpoints for creating an application token and fetching an application's details.

## Stack
- Ruby 3.3.4 / Rails 8.1
- MySQL 8.0
- Docker + Compose for local development

## Running locally
1. Ensure Docker is running.
2. From the project root, run:
   ```bash
   docker-compose up --build
   ```
   This builds the Rails image, installs gems, boots MySQL, runs `db:prepare`, and starts the server on http://localhost:3000.

## API

### Create application
```
POST /applications
Body: { "client_name": "Acme" }
```
Response: `201 Created`
```
{ "token": "generated_token", "name": "Acme", "chats_count": 0 }
```

### Get application
```
GET /applications/:token
```
Response: `200 OK`
```
{ "token": "...", "name": "...", "chats_count": 0 }
```

Returns `404` if the token does not exist.
