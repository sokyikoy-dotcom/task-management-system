# Taskflow Task Management

A lightweight task management application for organizing work in one place. Create tasks with descriptions, priorities, and due dates; track progress; and quickly find work with status filters and search.

## Features

- Create, edit, complete, and delete tasks
- Optional descriptions and due dates
- Low, medium, and high priority labels
- All, Active, and Completed filters
- Search task titles and descriptions
- Responsive interface with loading, error, and empty states
- MongoDB-backed persistence and Docker Compose deployment

## Tech stack

- **Frontend:** Vue 3, Vite, Axios
- **Backend:** Node.js, Express, Mongoose
- **Database:** MongoDB 7
- **Deployment:** Docker Compose and Nginx

## Project structure

```text
.
├── backend/
│   ├── config/db.js
│   ├── controllers/taskController.js
│   ├── models/Task.js
│   ├── routes/taskRoutes.js
│   ├── server.js
│   └── .env.example
├── frontend/
│   ├── src/
│   │   ├── api.js
│   │   ├── App.vue
│   │   └── style.css
│   └── .env.example
├── docker-compose.bootstrap.yml
├── nginx/default.conf
├── nginx/bootstrap.conf
├── scripts/renew-certificates.sh
├── docker-compose.yml
└── docker-compose.local.yml
```

## API

The API is served from `/api/tasks`.

| Method | Endpoint | Description | Success response |
| --- | --- | --- | --- |
| `GET` | `/api/tasks` | List tasks, newest first | `200` and a task array |
| `POST` | `/api/tasks` | Create a task | `201` and the created task |
| `PUT` | `/api/tasks/:id` | Update task fields | `200` and the updated task |
| `DELETE` | `/api/tasks/:id` | Delete a task | `200` and a confirmation message |
| `GET` | `/health` | Check backend availability | `200` and `{ "status": "ok" }` |

Task fields:

| Field | Type | Rules |
| --- | --- | --- |
| `title` | String | Required, trimmed, up to 120 characters |
| `description` | String | Optional, up to 500 characters |
| `priority` | String | `low`, `medium`, or `high`; defaults to `medium` |
| `dueDate` | Date | Optional |
| `completed` | Boolean | Defaults to `false` |
| `createdAt`, `updatedAt` | Date | Maintained automatically |

Invalid task IDs return `400`; valid IDs for missing tasks return `404`. Validation errors return `400`, and unexpected server errors return JSON with status `500`.

## Run locally with Docker

Install Docker Desktop, start Docker, and run these commands from the project root:

```powershell
docker compose -f docker-compose.yml -f docker-compose.local.yml up -d --build
docker compose -f docker-compose.yml -f docker-compose.local.yml ps
```

Open the frontend at [http://localhost:8081](http://localhost:8081). The backend health endpoint is [http://localhost:5000/health](http://localhost:5000/health).

Stop the local services with:

```powershell
docker compose -f docker-compose.yml -f docker-compose.local.yml down
```

MongoDB data is stored in the `mongo_data` Docker volume and remains available after stopping the services.

## Environment variables

| Variable | Used by | Description | Example |
| --- | --- | --- | --- |
| `PORT` | Backend | HTTP port for the API | `5000` |
| `MONGODB_URI` | Backend | MongoDB connection string | `mongodb://db:27017/taskdb` |
| `CORS_ORIGINS` | Backend | Comma-separated browser origins permitted to call the API | `https://taskmenagment.duckdns.org` |
| `VITE_API_URL` | Frontend | API base URL, embedded when the frontend is built | `http://localhost:5000` |

Example files are provided at `backend/.env.example` and `frontend/.env.example`. Docker Compose supplies the backend values and sets the frontend URL through its build argument. The local Compose override uses `http://localhost:5000`.

## AWS deployment guide

1. **Launch an EC2 instance.** Select Ubuntu Server 24.04 LTS, instance type `t3.small`, and a 20 GiB EBS root volume.
2. **Create and select a key pair.** Download and securely keep the private key; use it to connect to the instance over SSH.
3. **Configure the security group.** Allow inbound TCP ports 22 (SSH), 80 (HTTP), and 443 (HTTPS). Restrict SSH to your own IP address where possible.
4. **Allocate an Elastic IP** and associate it with the instance. Use this stable address for the DNS names and deployment configuration.
5. **Connect to the instance and install Docker and Git:**

   ```bash
   sudo apt update
   sudo apt install -y docker.io docker-compose-v2 git
   sudo systemctl enable --now docker
   sudo usermod -aG docker "$USER"
   newgrp docker
   ```

6. **Clone the repository:**

   ```bash
   git clone https://github.com/sokyikoy-dotcom/task-management-system.git
   cd task-management-system
   ```

7. **Point DuckDNS hostnames to the Elastic IP.** Configure these DuckDNS records to resolve to the EC2 Elastic IP:

   ```bash
   taskmenagment.duckdns.org
   apitaskmenagement.duckdns.org
   backendtaskmenagement.duckdns.org
   ```

8. **Create the shared password file.** The command prompts for a password and stores only a bcrypt hash:

   ```bash
   mkdir -p ssl/auth ssl/certbot/conf ssl/certbot/www
   docker run --rm -it -v "$PWD/ssl/auth:/auth" httpd:2.4-alpine htpasswd -B -c /auth/.htpasswd taskflow
   chmod 600 ssl/auth/.htpasswd
   ```

9. **Start the temporary HTTP-only setup** so Let's Encrypt can reach its challenge endpoint:

   ```bash
   docker compose -f docker-compose.yml -f docker-compose.bootstrap.yml up -d --build
   ```

10. **Request one certificate for all three hostnames.** Certbot asks for an email address and agreement to its terms:

    ```bash
    docker compose --profile certbot run --rm certbot certonly \
      --webroot -w /var/www/certbot \
      --cert-name taskmenagment.duckdns.org \
      -d taskmenagment.duckdns.org \
      -d apitaskmenagement.duckdns.org \
      -d backendtaskmenagement.duckdns.org \
      --agree-tos
    ```

11. **Switch to the HTTPS configuration:**

    ```bash
    docker compose up -d --build
    docker compose exec nginx nginx -t
    ```

    Open `https://taskmenagment.duckdns.org`. The browser will ask for the shared username `taskflow` and the password created in step 8. HTTP redirects to HTTPS; the app and API are protected by the same password. The API is also available on the API hostname, and the backend health endpoint on the backend hostname.

12. **Schedule certificate renewal.** Run `crontab -e` and add a daily job (adjust the project path if needed):

    ```cron
    17 3 * * * cd /home/ubuntu/task-management-system && sh scripts/renew-certificates.sh >> /home/ubuntu/certbot-renew.log 2>&1
    ```

Live links:

- [Frontend](https://taskmenagment.duckdns.org)
- [Backend health check](https://backendtaskmenagement.duckdns.org/health)
- [API tasks](https://apitaskmenagement.duckdns.org/api/tasks)

The `.htpasswd` file and Let's Encrypt files under `ssl/` are excluded from Git. Keep them on the server and never commit the password or private keys.

## Challenges and solutions

- **Small disk:** The initial EBS volume was too small, so it was resized to 20 GiB.
- **Not enough RAM on `t3.micro`:** The instance was upgraded to `t3.small` and swap was added to provide additional memory headroom.
- **Changing public IP:** An Elastic IP keeps the address stable across instance stops and starts.
- **Frontend API URL changes:** `VITE_API_URL` is embedded when Vite builds the frontend. Rebuild the frontend after changing it so the deployed app uses the new API URL.

## Troubleshooting

- **The frontend cannot reach the API:** Confirm `VITE_API_URL` is correct. Since it is embedded at build time, rebuild the frontend after changing it.
- **The backend cannot connect to MongoDB:** Check that the database container is healthy and `MONGODB_URI` uses the Docker service name `db` when running Compose.
- **The app is not available on the expected port:** Run `docker compose -f docker-compose.yml -f docker-compose.local.yml ps` and check for port conflicts on `8081` or `5000`.
- **A task request returns `400`:** Check that the title is not blank, the priority is one of the supported values, and any supplied task ID is a valid MongoDB ObjectId.
- **A task request returns `404`:** The task ID is valid, but no matching task exists.
- **Nginx routes to the wrong service:** Confirm the request Host header matches a `server_name` in `nginx/default.conf`, then restart the stack after configuration changes.
