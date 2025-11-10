## Solar Ownership Manager

### Overview
This PR introduces a community solar investment platform that enables fractional ownership of solar projects, automated energy credit distribution, and democratic governance of maintenance decisions.

### Key Features

**Project Management**
- Create community solar projects with funding goals and capacity specifications
- Multi-tier investment system (Bronze, Silver, Gold, Platinum) with different share multipliers
- Fractional ownership tracking with transparent share allocation
- Project lifecycle management from funding to activation

**Investment System**
- Flexible investment tiers accommodating different budget levels
- Automatic share calculation based on investment amount and tier
- Support for multiple investments in the same project
- Investor profile tracking across all projects

**Energy Production Tracking**
- Period-based energy production recording by project organizers
- Third-party verification system for production data
- Automated credit distribution based on ownership shares
- Individual credit claiming mechanism for investors

**Credit Distribution**
- Proportional credit allocation based on share ownership
- Historical tracking of all credit distributions
- Individual investor credit earnings tracking
- Transparent distribution records on-chain

**Maintenance Governance**
- Community-driven maintenance proposal system
- Share-weighted voting on maintenance decisions
- Democratic approval process with voting deadlines
- Transparent fund management for maintenance costs
- Voluntary maintenance fund contributions

**Investor Profiles**
- Comprehensive investor tracking across all investments
- Total investment and credit earnings history
- Project participation counting
- Profile customization with investor names

### Contract Functions

**Public Functions - Project Management:**
- `create-project` - Initialize new community solar project
- `invest-in-project` - Invest with automatic share calculation
- `activate-project` - Activate project after reaching funding goal

**Public Functions - Energy Production:**
- `record-production` - Record energy production for a period
- `verify-production` - Verify production data (admin only)
- `distribute-credits` - Calculate and prepare credit distribution
- `claim-credits` - Investors claim their earned credits

**Public Functions - Maintenance:**
- `create-maintenance-proposal` - Submit maintenance proposal
- `vote-maintenance` - Vote on proposals with share weight
- `execute-maintenance` - Execute approved maintenance proposals
- `contribute-to-maintenance` - Voluntary maintenance fund contributions

**Public Functions - Profile:**
- `update-investor-profile` - Update investor profile information

**Read-Only Functions:**
- `get-project` - Retrieve project details
- `get-investment` - Get investor's investment in a project
- `get-production` - Fetch production data for a period
- `get-distribution` - Retrieve credit distribution details
- `get-investor-profile` - Get investor profile information
- `get-maintenance-proposal` - Fetch maintenance proposal details
- `get-investor-credits` - Check claimed credits for distribution

### Technical Details
- **Contract Length:** 476 lines
- **Data Maps:** 8 (solar-projects, project-investments, energy-production, credit-distributions, investor-credits, maintenance-proposals, maintenance-votes, investor-profiles)
- **Investment Tiers:** 4 levels with multipliers (10x, 25x, 50x, 100x)
- **Governance:** Share-weighted voting system
- **Payment Model:** Escrow-based with STX transfers

### Investment Tier System
- **Bronze:** 10x share multiplier
- **Silver:** 25x share multiplier  
- **Gold:** 50x share multiplier
- **Platinum:** 100x share multiplier

### Governance Model
- Proposals require majority approval (votes-for > votes-against)
- Voting power proportional to ownership shares
- Voting deadline of 1440 blocks (~10 days)
- Execution by project organizer after approval

### Testing
Run `clarinet check` to verify contract syntax and functionality.

### Benefits
- **Democratized Access:** Enable solar investment without rooftop installation
- **Transparent Operations:** All transactions and governance on-chain
- **Fair Distribution:** Automated proportional credit allocation
- **Community Control:** Democratic decision-making for maintenance
- **Lower Barriers:** Flexible investment tiers for all budget levels