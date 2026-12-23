# AWS SAA-C03 Study Notes

Notes and labs for the AWS Certified Solutions Architect Associate exam (SAA-C03). The notes are in Vietnamese.

## Contents

In `documents/`:

| Part | Topic |
|---|---|
| 00 | Setup, EC2 and VPC labs |
| 01 | Compute and networking |
| 02 | Storage |
| 03 | Databases and high availability |
| 04 | Serverless and containers |
| 05 | Security, monitoring and cost |
| 06 | Migration and disaster recovery |
| 07 | Infrastructure as code |
| 08 | Exam practice |

## Clean up after a lab

- `check-resource.sh` lists resources that are still running (EC2, EBS, NAT, RDS).
- `clean-resource.sh` deletes resources with [aws-nuke](https://github.com/ekristen/aws-nuke), using `nuke-config.yml`.

> **Warning:** `clean-resource.sh` runs with `--no-dry-run`, so it deletes resources permanently. Change the account IDs in `nuke-config.yml` first, and only use it on an account meant for learning.

The aws-nuke archive and `LICENSE` in this repo come from [ekristen/aws-nuke](https://github.com/ekristen/aws-nuke).
