# Chore-Priority-Inversion-Manager

A Clarity smart contract system that ensures low-priority chores preempt all meaningful work. This project implements a humorous yet functional blockchain-based task management system where household chores take precedence over everything else.

## Overview

The Chore-Priority-Inversion-Manager is a decentralized system built on the Stacks blockchain using Clarity smart contracts. It consists of two core contracts that manage the chaotic world of household tasks:

1. **vacuum-driven-architecture** - Triggers deep cleaning activities when deadlines approach
2. **laundry-event-sourcing** - Tracks and stores the lifecycle of laundry items, particularly socks

## Features

### Vacuum-Driven Architecture
- **Deadline Detection**: Automatically triggers cleaning tasks when work deadlines are near
- **Priority Escalation**: Increases urgency of cleaning tasks as deadlines approach
- **Task Scheduling**: Manages vacuum sessions and cleaning priorities
- **Emergency Mode**: Activates deep cleaning protocols at critical times

### Laundry Event Sourcing
- **Sock State Tracking**: Records the journey of socks from paired to legendary status
- **Event History**: Maintains complete audit trail of laundry events
- **Missing Sock Registry**: Catalogs socks that achieve legendary "lost" status
- **Pairing Logic**: Manages sock matching and pair formation

## Architecture

The system is built with two independent smart contracts that operate without cross-contract calls or trait usage, following Clarity best practices.

### Data Structures
- Maps for storing task states and sock inventories
- Event logs for tracking state transitions
- Priority queues for managing task urgency
- Timestamped records for deadline calculations

### Core Functions
- Task creation and priority management
- Deadline monitoring and alert systems
- Sock lifecycle management
- State transition recording

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Git

### Installation

```bash
# Clone the repository
git clone https://github.com/lamibello80-ai/Chore-Priority-Inversion-Manager.git

# Navigate to project directory
cd Chore-Priority-Inversion-Manager

# Install dependencies
npm install
```

### Development

```bash
# Check contract syntax
clarinet check

# Run tests
clarinet test

# Open Clarinet console
clarinet console
```

## Contract Details

### vacuum-driven-architecture.clar
Manages the lifecycle of cleaning tasks with deadline-aware prioritization. Key features include:
- Deadline proximity detection (T-minus 2 hours trigger)
- Priority inversion algorithms
- Cleaning task state management
- Emergency cleaning protocols

### laundry-event-sourcing.clar
Implements event sourcing pattern for laundry management. Key features include:
- Sock pair to legend state transitions
- Complete event history storage
- Missing item tracking
- Laundry lifecycle management

## Usage Examples

### Creating a Cleaning Task
```clarity
(contract-call? .vacuum-driven-architecture create-task 
    u120 ;; deadline in minutes
    u5)  ;; priority level
```

### Recording Sock Events
```clarity
(contract-call? .laundry-event-sourcing record-sock-event
    "left-blue-sock"
    "paired")
```

## Testing

Run the full test suite:
```bash
clarinet test
```

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

This project is open source and available under the MIT License.

## Acknowledgments

Built with Clarity and Clarinet on the Stacks blockchain. Special thanks to the household chaos that inspired this project.

## Contact

Project Link: [https://github.com/lamibello80-ai/Chore-Priority-Inversion-Manager](https://github.com/lamibello80-ai/Chore-Priority-Inversion-Manager)
