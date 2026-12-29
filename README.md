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

The setup does not create the API Deployment and Service. The corrected files and the answers to Q1-Q9 are in [REPORT.md](SmartCampus_Preparation/REPORT.md).
Never commit `.env`.
