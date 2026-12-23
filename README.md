# Apples App

A small "Hello World" web page that shows how many apples are in the database.
Every component runs in its own container.

## Architecture

```mermaid
flowchart LR
  browser[Browser] -->|port 8080| nginx
  subgraph host[Docker host]
    nginx[Nginx load balancer]
    app1[Node.js app 1]
    app2[Node.js app 2]
    mongo[MongoDB]
    volume[(mongo-data volume)]
    nginx -->|frontend network| app1
    nginx -->|frontend network| app2
    app1 -->|backend network| mongo
    app2 -->|backend network| mongo
    mongo --- volume
  end
```

| Component | Image | Role |
|---|---|---|
| Nginx | Red Hat UBI 9 | Load balancer, the only component with a published port |
| Node.js (x2) | Red Hat UBI 9 | Reads the number of apples from the DB and returns the page |
| MongoDB 8.0 | MongoDB on UBI 9 | Stores the fruits, loaded from `db/init.js` on first start |

## Run it

Requirements: Linux or WSL2, Git, curl, and Docker with Compose 2.17 or newer.

```bash
git clone https://github.com/randubnikov/apples-app.git
cd apples-app
./scripts/up.sh
```

Then open http://localhost:8080

| Script | What it does |
|---|---|
| `scripts/up.sh` | Builds and starts everything, then runs the tests |
| `scripts/test.sh` | Checks that the page shows 5 apples and both app containers respond |
| `scripts/down.sh` | Stops everything and deletes the data |

## Cloud deployment (AWS)

Live demo: http://63.186.228.205:8080

```mermaid
flowchart LR
  push[Push to main] --> test[GitHub Actions: build and test]
  test --> tf[Terraform]
  tf --> ec2[EC2 server running the same containers]
  user[Browser] -->|port 8080| ec2
```

Every push to `main` is tested on a clean machine. If the tests pass, Terraform
replaces the EC2 server, which runs the same `scripts/up.sh`. The IP address stays
the same, and the site is down for a few minutes during the replacement.

| File | What it does |
|---|---|
| `infra/bootstrap.sh` | Run once in AWS CloudShell: state bucket and deploy role |
| `infra/main.tf` | Server, fixed IP and firewall (only port 8080 is open) |
| `.github/workflows/ci.yml` | Test, deploy, then test the live site |
| `.github/workflows/destroy.yml` | Manual button that deletes the server |

GitHub signs in to AWS with OIDC, so no AWS access keys are stored anywhere.
The cloud part is optional. To run the project you only need `./scripts/up.sh`.

## Design decisions

- **Two networks:** Nginx cannot reach MongoDB directly. Only the app can.
- **Health checks:** the app starts only after the data is loaded, and Nginx starts only after the app is healthy.
- **Non-root app:** the Node.js process runs as user 1001.
- **Locked dependencies:** `package-lock.json` gives everyone the same package versions.

## Known limitations

- MongoDB runs without a password. It is not published outside Docker, but production would need authentication.
- Everything runs on one host, so the load balancer protects against a failed app container, not a failed server.
- The site uses HTTP. Production would need HTTPS and a domain.
- Deleting and recreating the server resets the data to `db/init.js`.

## Use of AI

This project was built step by step with the help of Claude.
