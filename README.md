# Chat System API

Simple Rails API that manages client applications, chats, and messages. Applications can create chats asynchronously, stream message creation through RabbitMQ/Redis, persist messages in MySQL, and index/search message content via Elasticsearch.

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

### Create chat
```
POST /applications/:application_token/chats
```
Response: `201 Created`
```
{ "chat_number": 1 }
```
Generates the next chat number in Redis and enqueues the creation request on RabbitMQ. The chat record is persisted asynchronously by `ChatCreationWorker`.

### List chats
```
GET /applications/:application_token/chats
```
Response: `200 OK`
```
[
  { "id": 1, "token": "...", "chat_number": 1, "messages_count": 0 }
]
```

### Create message
```
POST /applications/:application_token/chats/:chat_number/messages
Body: { "message_data": "hello world" }
```
Response: `202 Accepted`
```
{ "message_number": 1 }
```
Generates the next `message_number` via Redis (`INCR`), enqueues the payload on RabbitMQ, and persists/indexes it asynchronously. The worker upserts into MySQL and Elasticsearch and retries via queue re-delivery on failures.

### List messages
```
GET /applications/:application_token/chats/:chat_number/messages
```
Response: `200 OK`
```
[
  { "id": 1, "message_data": "hello world", "message_number": 1, "chat_id": 1 }
]
```

### Search messages
```
GET /applications/:application_token/chats/:chat_number/messages/search?text-partial=query
```
Response: `200 OK`
```
[
  { "id": 1, "message_data": "hello world", "message_number": 1, "chat_id": 1 }
]
```
Search results are returned from Elasticsearch using a prefix match over `message_data`.
