# Chat System 

Simple Rails appgi that manages client applications, chats, and messages. Applications can create chats asynchronously, stream message creation through RabbitMQ/Redis, persist messages in MySQL, and index/search message content via Elasticsearch.

## Stack
- Ruby 3.3.4 / Rails 8.1
- MySQL 8.0
- Redis (for distributed counters)
- RabbitMQ (for message queuing)
- Elasticsearch (for full-text search)
- Docker + Compose for local development

## Running locally
1. Ensure Docker is running.
2. From the project root, run:
   ```bash
   docker-compose up --build
   ```
   This builds the Rails image, installs gems, boots MySQL, Redis, RabbitMQ, and Elasticsearch, runs `db:prepare`, and starts the server on http://localhost:3000.

## Architecture Overview

```
┌─────────┐
│ Client  │
└────┬────┘
     │
     │ HTTP Requests
     ▼
┌─────────────────────────────────────────────────────────────┐
│                    Rails API Server                          │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
│  │ Applications │  │    Chats     │  │   Messages   │      │
│  │  Controller  │  │  Controller  │  │  Controller  │      │
│  └──────────────┘  └──────────────┘  └──────────────┘      │
└───────┬──────────────────┬──────────────────┬───────────────┘
        │                  │                  │
        │                  │                  │
        ▼                  ▼                  ▼
┌──────────────┐  ┌──────────────┐  ┌──────────────┐
│    MySQL     │  │    Redis     │  │  RabbitMQ    │
│              │  │              │  │              │
│ Applications │  │ INCR counters│  │   Queues:    │
│    Chats     │  │ for chat_num │  │ - chat_queue │
│   Messages   │  │ & msg_num    │  │ - msg_queue  │
└──────────────┘  └──────────────┘  └──────┬───────┘
                                           │
                                           │ Messages
                                           ▼
                                    ┌──────────────┐
                                    │   Workers    │
                                    │              │
                                    │ ChatCreation │
                                    │ MessageCreat │
                                    └──────┬───────┘
                                           │
                    ┌──────────────────────┼──────────────┐
                    │                      │              │
                    ▼                      ▼              │
            ┌──────────────┐      ┌──────────────┐       │
            │    MySQL     │      │ Elasticsearch│       │
            │              │      │              │       │
            │ Insert Chat  │      │ Index Message│       │
            │ Insert Msg   │      │ (inverted    │       │
            │              │      │  index)     │       │
            └──────┬───────┘      └──────────────┘       │
                   │                                      │
                   │                                      │
                   │  ┌──────────────────────────────────┘
                   │  │
                   │  │ (every 50 min)
                   │  │
                   ▼  ▼
            ┌──────────────┐
            │   Scheduler  │
            │              │
            │ Read counts  │
            │ Update counts│
            └──────┬───────┘
                   │
                   │ Write back
                   ▼
            ┌──────────────┐
            │    MySQL     │
            │              │
            │ Update       │
            │ chats_count  │
            │ messages_count│
            └──────────────┘
```

## Design Decisions

### 1. Redis INCR for Sequential Number Generation

**Why:**
- **Performance**: Avoids database hits during API request handling. Redis is in-memory and extremely fast.
- **Race Condition Prevention**: Redis INCR is atomic and single-threaded, ensuring no duplicate numbers even when multiple servers make concurrent requests.
- **Scalability**: Multiple API servers can safely generate unique sequential numbers without coordination.

**Implementation:**
- `chat_number`: Redis key `application:{token}` → INCR returns next chat number
- `message_number`: Redis key `application:{token}:chat:{chat_number}` → INCR returns next message number

### 2. RabbitMQ for Asynchronous Processing

**Why:**
- **Performance**: API responds immediately without waiting for database writes or Elasticsearch indexing.
- **Decoupling**: Separates API response time from heavy backend operations.
- **Reliability**: Failed operations can be retried via queue re-delivery.
- **Scalability**: Workers can be scaled independently from API servers.

**Implementation:**
- Chat creation: API enqueues → `ChatCreationWorker` processes → Inserts into MySQL
- Message creation: API enqueues → `MessageCreationWorker` processes → Inserts into MySQL + Elasticsearch

### 3. Elasticsearch for Full-Text Search

**Why:**
- **Inverted Index**: Elasticsearch uses inverted indexes for efficient partial text matching.
- **Performance**: Fast search across large volumes of message data.
- **Flexibility**: Supports complex queries (prefix matching, phrase matching, etc.).

**Implementation:**
- Messages are indexed with `message_data`, `message_number`, `chat_id`
- Search uses `match_phrase_prefix` for partial text matching
- Updates to messages trigger re-indexing

### 4. Composite Indexes for Query Performance

**Why:**
- **Query Optimization**: Composite indexes speed up queries that filter on multiple columns.
- **Uniqueness Constraints**: Enforce business rules (e.g., unique chat_number per application, unique message_number per chat).

**Implementation:**
- `chats`: `(token, chat_number)` - unique index for fast lookups and uniqueness
- `messages`: `(chat_id, message_number)` - unique index for fast lookups and uniqueness
- `messages`: `(chat_id)` - index on foreign key for faster joins

## Database Schema

**Note:** Primary keys (PK) are automatically indexed by MySQL, so they are not listed separately in the indexes section.

```
┌─────────────────────────────────────┐
│         applications                │
├─────────────────────────────────────┤
│ PK token (string) [auto-indexed]   │
│    name (string)                    │
│    chats_count (bigint)             │
│    created_at, updated_at            │
├─────────────────────────────────────┤
│ Additional Indexes:                 │
│ (none - PK provides unique index)   │
└─────────────────────────────────────┘
            │
            │ 1:N (token)
            ▼
┌─────────────────────────────────────┐
│            chats                     │
├─────────────────────────────────────┤
│ PK id (bigint) [auto-indexed]       │
│ FK token (string) → applications     │
│    chat_number (bigint)             │
│    messages_count (bigint)           │
│    created_at, updated_at            │
├─────────────────────────────────────┤
│ Additional Indexes:                 │
│ - UNIQUE(token, chat_number)        │
│   [idx_token_chat_number]           │
└─────────────────────────────────────┘
            │
            │ 1:N (chat_id)
            ▼
┌─────────────────────────────────────┐
│          messages                    │
├─────────────────────────────────────┤
│ PK id (bigint) [auto-indexed]       │
│ FK chat_id (bigint) → chats         │
│    message_data (text, 4GB limit)   │
│    message_number (bigint)          │
│    created_at, updated_at            │
├─────────────────────────────────────┤
│ Additional Indexes:                 │
│ - UNIQUE(chat_id, message_number)   │
│   [idx_token_message_number]        │
│ - INDEX(chat_id)                    │
│   [index_messages_on_chat_id]       │
└─────────────────────────────────────┘
```

## API Endpoints

### Applications

#### Create Application
```bash
POST /applications
Content-Type: application/json

{
  "client_name": "Acme Corp"
}
```

**Response:** `201 Created`
```json
{
  "token": "4b7017ecb840440096935ef7a50b20da",
  "name": "Acme Corp",
  "chats_count": 0
}
```

**Test:**
```bash
curl -X POST http://localhost:3000/applications \
  -H "Content-Type: application/json" \
  -d '{"client_name": "Acme Corp"}'
```

#### List All Applications
```bash
GET /applications
```

**Response:** `200 OK`
```json
[
  {
    "token": "4b7017ecb840440096935ef7a50b20da",
    "name": "Acme Corp",
    "chats_count": 2
  }
]
```

**Test:**
```bash
curl http://localhost:3000/applications
```

#### Get Application
```bash
GET /applications/:token
```

**Response:** `200 OK`
```json
{
  "token": "4b7017ecb840440096935ef7a50b20da",
  "name": "Acme Corp",
  "chats_count": 2
}
```

**Test:**
```bash
curl http://localhost:3000/applications/4b7017ecb840440096935ef7a50b20da
```

#### Update Application
```bash
PATCH /applications/:token
Content-Type: application/json

{
  "name": "Updated Application Name"
}
```

**Response:** `200 OK`
```json
{
  "token": "4b7017ecb840440096935ef7a50b20da",
  "name": "Updated Application Name",
  "chats_count": 2
}
```

**Test:**
```bash
curl -X PATCH http://localhost:3000/applications/4b7017ecb840440096935ef7a50b20da \
  -H "Content-Type: application/json" \
  -d '{"name": "Updated Application Name"}'
```

### Chats

#### Create Chat
```bash
POST /applications/:application_token/chats
```

**Response:** `201 Created`
```json
{
  "chat_number": 1
}
```

Generates the next chat number in Redis and enqueues the creation request on RabbitMQ. The chat record is persisted asynchronously by `ChatCreationWorker`.

**Test:**
```bash
curl -X POST http://localhost:3000/applications/4b7017ecb840440096935ef7a50b20da/chats
```

#### List Chats
```bash
GET /applications/:application_token/chats
```

**Response:** `200 OK`
```json
[
  {
    "token": "4b7017ecb840440096935ef7a50b20da",
    "chat_number": 1,
    "messages_count": 5
  },
  {
    "token": "4b7017ecb840440096935ef7a50b20da",
    "chat_number": 2,
    "messages_count": 3
  }
]
```

**Test:**
```bash
curl http://localhost:3000/applications/4b7017ecb840440096935ef7a50b20da/chats
```

#### Get Chat
```bash
GET /applications/:application_token/chats/:chat_number
```

**Response:** `200 OK`
```json
{
  "token": "4b7017ecb840440096935ef7a50b20da",
  "chat_number": 1,
  "messages_count": 5
}
```

**Test:**
```bash
curl http://localhost:3000/applications/4b7017ecb840440096935ef7a50b20da/chats/1
```

### Messages

#### Create Message
```bash
POST /applications/:application_token/chats/:chat_number/messages
Content-Type: application/json

{
  "message_data": "Hello, this is a test message"
}
```

**Response:** `202 Accepted`
```json
{
  "message_number": 1
}
```

Generates the next `message_number` via Redis (`INCR`), enqueues the payload on RabbitMQ, and persists/indexes it asynchronously. The worker upserts into MySQL and Elasticsearch and retries via queue re-delivery on failures.

**Test:**
```bash
curl -X POST http://localhost:3000/applications/4b7017ecb840440096935ef7a50b20da/chats/1/messages \
  -H "Content-Type: application/json" \
  -d '{"message_data": "Hello, this is a test message"}'
```

#### List Messages
```bash
GET /applications/:application_token/chats/:chat_number/messages
```

**Response:** `200 OK`
```json
[
  {
    "message_data": "Hello, this is a test message",
    "message_number": 1
  },
  {
    "message_data": "Another message",
    "message_number": 2
  }
]
```

**Test:**
```bash
curl http://localhost:3000/applications/4b7017ecb840440096935ef7a50b20da/chats/1/messages
```

#### Get Message
```bash
GET /applications/:application_token/chats/:chat_number/messages/:message_number
```

**Response:** `200 OK`
```json
{
  "message_data": "Hello, this is a test message",
  "message_number": 1
}
```

**Test:**
```bash
curl http://localhost:3000/applications/4b7017ecb840440096935ef7a50b20da/chats/1/messages/1
```

#### Update Message
```bash
PATCH /applications/:application_token/chats/:chat_number/messages/:message_number
Content-Type: application/json

{
  "message_data": "Updated message content"
}
```

**Response:** `200 OK`
```json
{
  "message_data": "Updated message content",
  "message_number": 1
}
```

**Note:** This also re-indexes the message in Elasticsearch automatically.

**Test:**
```bash
curl -X PATCH http://localhost:3000/applications/4b7017ecb840440096935ef7a50b20da/chats/1/messages/1 \
  -H "Content-Type: application/json" \
  -d '{"message_data": "Updated message content"}'
```

#### Search Messages
```bash
GET /applications/:application_token/chats/:chat_number/messages/search?text-partial=hello
```

**Response:** `200 OK`
```json
[
  {
    "message_data": "Hello, this is a test message",
    "message_number": 1
  }
]
```

Search results are returned from Elasticsearch using a prefix match over `message_data`. Only messages from the specified chat are returned.

**Test:**
```bash
curl "http://localhost:3000/applications/4b7017ecb840440096935ef7a50b20da/chats/1/messages/search?text-partial=hello"
```

## Background Workers

### Chat Creation Worker
- Consumes messages from `chat_creation_queue`
- Inserts chat records into MySQL
- Handles retries on failure

### Message Creation Worker
- Consumes messages from `message_creation_queue`
- Inserts message records into MySQL
- Indexes messages in Elasticsearch
- Handles retries on failure

### Scheduler (Cron Job)
- Runs every 50 minutes
- Updates `chats_count` in `Application` table
- Updates `messages_count` in `Chat` table
- Uses temporary tables for efficient batch updates

## Error Responses

All endpoints may return the following error responses:

- `400 Bad Request` - Invalid parameters
- `404 Not Found` - Resource not found
- `422 Unprocessable Entity` - Validation errors
- `503 Service Unavailable` - External service (Redis, RabbitMQ, Elasticsearch) unavailable

Example error response:
```json
{
  "error": "Application not found"
}
```

## Testing

The project includes a comprehensive test suite covering services, workers, and rake tasks. Tests use mocking for external services (Redis, RabbitMQ, Elasticsearch) to ensure fast, isolated, and reliable test execution.

### Running Tests

**Run all tests:**
```bash
docker-compose exec app bin/rails test
```

**Run specific test file:**
```bash
docker-compose exec app bin/rails test test/services/message_service_test.rb
```

**Run specific test method:**
```bash
docker-compose exec app bin/rails test test/services/message_service_test.rb:11
```

**Run all service tests:**
```bash
docker-compose exec app bin/rails test test/services/
```

**Run all worker tests:**
```bash
docker-compose exec app bin/rails test test/workers/
```

**Run all rake task tests:**
```bash
docker-compose exec app bin/rails test test/lib/tasks/
```

**Verbose output (shows test names as they run):**
```bash
docker-compose exec app bin/rails test --verbose
```

### Test Structure

```
test/
├── test_helper.rb              # Test configuration and setup
├── services/                    # Service layer tests
│   ├── message_service_test.rb
│   ├── chat_service_test.rb
│   └── message_search_service_test.rb
├── workers/                     # Worker tests
│   ├── message_creation_worker_test.rb
│   └── chat_creation_worker_test.rb
└── lib/tasks/                  # Rake task tests
    └── update_counts_test.rb
```

### Test Coverage

**Services (3 test files, 8 tests):**
- `MessageServiceTest`: Redis INCR for message numbers, RabbitMQ enqueueing, error handling
- `ChatServiceTest`: Redis INCR for chat numbers, RabbitMQ enqueueing
- `MessageSearchServiceTest`: Elasticsearch indexing, search functionality, error handling

**Workers (2 test files, 8 tests):**
- `MessageCreationWorkerTest`: Message processing, validation, idempotency, Elasticsearch indexing
- `ChatCreationWorkerTest`: Chat creation logic

**Rake Tasks (1 test file, 6 tests):**
- `UpdateCountsTaskTest`: Count updates for chats and messages, edge cases, multiple entities

**Total:** 26 tests, 68 assertions

### Testing Approach

- **Mocking Strategy**: External services (Redis, RabbitMQ, Elasticsearch) are mocked using `fakeredis`, `mocha`, and `webmock` to ensure fast, isolated tests
- **Real Database**: Uses test database for ActiveRecord models and database operations
- **Focus**: Tests focus on business logic (services, workers) rather than HTTP layer (controllers)
- **Parallel Execution**: Tests run in parallel for faster execution

### Test Dependencies

The following gems are used for testing (in `Gemfile`):
- `fakeredis` - In-memory Redis for testing
- `webmock` - HTTP request mocking (for Elasticsearch)
- `mocha` - Stubbing and mocking library
