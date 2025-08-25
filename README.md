# Food Service Inspection & Compliance Monitoring System

A comprehensive blockchain-based system for managing food service inspections, health code compliance, and public safety coordination using Clarity smart contracts.

## System Overview

This system provides a decentralized platform for health departments, restaurants, and regulatory bodies to manage food safety compliance through five interconnected smart contracts:

### Core Contracts

1. **Restaurant Management (`restaurant-registry.clar`)**
    - Restaurant registration and profile management
    - License tracking and renewal
    - Ownership and contact information

2. **Inspection Scheduling (`inspection-scheduler.clar`)**
    - Automated inspection scheduling
    - Inspector assignment and availability
    - Inspection result recording and scoring

3. **Violation Tracking (`violation-tracker.clar`)**
    - Health code violation documentation
    - Follow-up requirement tracking
    - Violation severity classification

4. **Certification System (`certification-manager.clar`)**
    - Employee food safety certification verification
    - Training requirement tracking
    - Certification expiration monitoring

5. **Supply Chain & Alerts (`supply-chain-alerts.clar`)**
    - Food supplier verification
    - Public health alert coordination
    - Outbreak response management

## Key Features

### Restaurant Management
- Secure restaurant registration with unique identifiers
- License status tracking and renewal notifications
- Owner and manager contact information management
- Operating status and capacity tracking

### Inspection System
- Risk-based inspection scheduling algorithms
- Inspector certification and assignment tracking
- Comprehensive inspection scoring (0-100 scale)
- Automated follow-up scheduling for violations

### Compliance Monitoring
- Real-time violation tracking and categorization
- Severity-based response protocols (Critical, Major, Minor)
- Compliance timeline tracking and enforcement
- Public transparency through violation history

### Certification Verification
- Employee food safety certification database
- Training completion tracking and verification
- Automatic expiration notifications
- Certification renewal management

### Supply Chain Safety
- Approved supplier registry and verification
- Food source traceability and documentation
- Public health alert distribution system
- Outbreak coordination and response tracking

## Data Structures

### Restaurant Profile
```clarity
{
  id: uint,
  name: (string-ascii 100),
  address: (string-ascii 200),
  license-number: (string-ascii 50),
  license-expiry: uint,
  owner-principal: principal,
  status: (string-ascii 20),
  risk-level: uint
}
