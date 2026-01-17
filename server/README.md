## Chat server (OpenAI) for Flutter app

This server keeps the OpenAI API key off the mobile app.

### Setup

1) Copy env file:

- Copy `.env.example` → `.env`
- Put your key in `OPENAI_API_KEY`

2) Install deps:

```bash
cd server
npm install
```

3) Run:

```bash
npm run dev
```

### Endpoints

- `GET /health` → `{ ok: true }`
- `POST /chat` → `{ response: "..." }`
- `POST /admin/login` → `{ token: "..." }`
- `GET /admin/users` → `{ users: [...] }` (requires admin token)
- `POST /admin/users` → `{ ok: true, id: "..." }` (requires admin token)
- `GET /admin/posts` → `{ posts: [...] }` (requires admin token)
- `GET /admin/comments` → `{ comments: [...] }` (requires admin token)

Body example:

```json
{ "message": "مرحبا", "language": "ar", "history": [] }
```

### Admin setup

Add these to `server/.env` (see `.env.example`):

- `SUPABASE_SERVICE_ROLE_KEY`
- `ADMIN_PASSWORD`
- `ADMIN_TOKEN_SECRET`

### Flutter (Android)

- Android emulator: use `http://10.0.2.2:3000`
- Physical phone: use your PC LAN IP, e.g. `http://192.168.1.10:3000`

