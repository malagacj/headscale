# Headscale Deployment

Self-hosted [Headscale](https://github.com/juanfont/headscale) control server deployment using Docker Compose with Nginx reverse proxy.

Headscale is an open-source, self-hosted implementation of the Tailscale control server. It allows you to create your own mesh VPN network without relying on Tailscale's hosted infrastructure.

## Prerequisites

- Docker and Docker Compose
- Nginx web server
- A domain name pointing to your server
- SSL/TLS certificate (recommended: Let's Encrypt via Certbot)

## Quick Start

### 1. Clone and Setup

```bash
git clone <your-repo-url>
cd headscale

# Create data directory for Headscale database and keys
mkdir -p data
```

### 2. Configure Headscale

Edit `config/config.yaml` if needed. The default configuration works out of the box with nginx reverse proxy:

- `server_url`: Can remain `http://127.0.0.1:8080` - Headscale auto-detects the real URL from nginx headers
- `listen_addr`: `0.0.0.0:8080` (Docker container)
- `database`: SQLite at `/var/lib/headscale/db.sqlite`

**Optional configurations:**
- Set `dns.base_domain` to your domain if using MagicDNS
- Configure ACL policies in `policy.path`
- Adjust IP allocation strategy in `prefixes.allocation`

### 3. Setup Nginx Reverse Proxy

Copy the nginx configuration template:

```bash
sudo cp nginx/headscale /etc/nginx/sites-available/headscale
```

Edit the file and replace `<domain_name>` with your actual domain:

```bash
sudo nano /etc/nginx/sites-available/headscale
```

```nginx
server {
    server_name your-domain.com;  # Change this!

    location / {
        proxy_pass http://127.0.0.1:8080;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

Enable the site:

```bash
sudo ln -s /etc/nginx/sites-available/headscale /etc/nginx/sites-enabled/
sudo nginx -t
sudo systemctl reload nginx
```

### 4. Setup SSL with Certbot

```bash
sudo certbot --nginx -d your-domain.com
```

Certbot will automatically configure SSL and HTTPS redirect in your nginx config.

### 5. Start Headscale

```bash
docker compose up -d
```

Verify it's running:

```bash
docker compose logs -f headscale
```

## Usage

### Create a User

```bash
docker exec headscale headscale users create <username>
```

### Generate Pre-Auth Key

Create a reusable key for registering devices:

```bash
docker exec headscale headscale preauthkeys create --reusable --user <username>
```

Or create a single-use key:

```bash
docker exec headscale headscale preauthkeys create --user <username>
```

### Register a Device

On your client device (laptop, phone, etc.), install Tailscale and run:

```bash
tailscale up --login-server https://your-domain.com --authkey <your-preauth-key>
```

### List Connected Nodes

```bash
docker exec headscale headscale nodes list
```

### List Users

```bash
docker exec headscale headscale users list
```

### Delete a User

```bash
docker exec headscale headscale users destroy --name <username>
```

## Configuration Details

### Docker Compose

The `docker-compose.yaml` configuration:
- Exposes port `8080` on `127.0.0.1` only (nginx handles external traffic)
- Exposes port `3478/UDP` for STUN (NAT traversal)
- Mounts `./data` for database and encryption keys
- Mounts `./config` for configuration files

### Network Architecture

```
Internet
    ↓
HTTPS (443) → Nginx (SSL termination)
    ↓
HTTP (127.0.0.1:8080) → Headscale Container
    ↓
SQLite Database (./data/db.sqlite)
```

**STUN Port**: UDP 3478 exposed directly for NAT hole-punching

### Important Nginx Headers

The nginx configuration passes these critical headers to Headscale:

- `Host`: The original domain name (e.g., `headscale.froylan.eu`)
- `X-Forwarded-Proto`: The original protocol (`https`)
- `X-Forwarded-For`: Client's real IP address
- `Upgrade` & `Connection`: For WebSocket support

Headscale reads these headers and uses them to tell clients the correct connection URL, even though `server_url` in the config is set to `http://127.0.0.1:8080`.

## Maintenance

### View Logs

```bash
docker compose logs -f headscale
```

### Restart Headscale

After config changes:

```bash
docker compose restart headscale
```

### Backup Database

```bash
# Stop the container first
docker compose down

# Backup the database
cp data/db.sqlite data/db.sqlite.backup

# Start again
docker compose up -d
```

### Update Headscale

```bash
docker compose pull
docker compose up -d
```

## Troubleshooting

### Clients Can't Connect

1. Verify nginx is forwarding correctly:
   ```bash
   curl -I https://your-domain.com
   ```

2. Check Headscale logs:
   ```bash
   docker compose logs headscale
   ```

3. Ensure firewall allows:
   - TCP 443 (HTTPS)
   - UDP 3478 (STUN)

### Database Errors

If you see database errors, check file permissions:

```bash
ls -la data/
# Ensure the directory is writable
```

### Port Already in Use

If port 8080 is already in use, edit `docker-compose.yaml` to use a different port:

```yaml
ports:
  - "127.0.0.1:8081:8080"  # Change 8081 to any free port
```

Then update your nginx config to proxy to the new port.

## Production Considerations

✅ This setup is production-ready with:
- SSL/TLS termination via nginx
- Database persistence with SQLite + WAL mode
- Automatic container restart (`restart: unless-stopped`)
- Secure port binding (8080 only on localhost)
- STUN for NAT traversal

**Recommendations:**
- Set up automated database backups
- Monitor logs for errors
- Keep Docker images updated
- Consider setting up monitoring (port 9090 exposes metrics)

## Reference Files

- `docker-compose.yaml` - Container orchestration
- `config/config.yaml` - Headscale configuration
- `nginx/headscale` - Nginx configuration template
- `commands.sh` - Common command examples

## Additional Resources

- [Headscale Documentation](https://headscale.net/)
- [Tailscale Client Downloads](https://tailscale.com/download)
- [Headscale GitHub](https://github.com/juanfont/headscale)
