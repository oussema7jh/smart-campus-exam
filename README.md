# SmartCampus Exam

Lab environment for the SOA & Microservices practical exam (Docker, Docker Compose, kind, kubectl).

## Contents

| Item | Purpose |
|---|---|
| `README.md` | This guide |
| `SmartCampus_Preparation/` | Supplied starter files and setup scripts |
| `ticket-service-v2.tar.gz` | Supplied `ticket-service:2.0.0` image |

## Setup in GitHub Codespaces

Open **Code > Codespaces > Create codespace on main**, then run:

```bash
cd SmartCampus_Preparation
bash setup.sh ../ticket-service-v2.tar.gz
```

The script needs an amd64 machine. Wait for `READY FOR EXAM`, then check again at any time before the exam with:

```bash
bash check_environment.sh
```

The API Deployment and Service are not created by the setup: they are part of the exam.
Never commit `.env`.
