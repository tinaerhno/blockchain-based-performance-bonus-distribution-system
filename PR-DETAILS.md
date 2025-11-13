## Performance-Based Bonus Distribution Contracts

### Overview
This PR delivers two smart contracts for an automated, transparent performance bonus system that distributes rewards based on verified work metrics and predefined achievement criteria.

### Changes

#### Performance Metric Contract
- **Employee registration system** with comprehensive profile tracking
- **Performance goal creation** with configurable targets, weights, and deadlines
- **Progress tracking mechanism** supporting real-time updates from multiple sources
- **Milestone achievement recording** with verified timestamps and notes
- **Authorized verifier management** for trusted metric validation
- **Multi-criteria scoring** with weighted goal contributions
- **Metric type configuration** with min/max value boundaries
- **Goal lifecycle management** including activation/deactivation controls

**Key Features:**
- Flexible goal structure supporting various metric types (sales, quality, efficiency)
- Performance score calculation based on achievement weights
- Comprehensive achievement history with verifier attribution
- Employee-level and contract-level pause capabilities
- Support for self-reported and admin-verified progress
- Deadline enforcement for time-bound goals

**Lines of Code:** 434

#### Bonus Payout Contract
- **Tiered bonus structure** with Bronze, Silver, Gold, and Platinum levels
- **Automated bonus calculation** based on performance scores
- **Flexible payout mechanisms** including instant, pending, and spot bonuses
- **Bonus pool management** with category-based allocation
- **Employee enrollment system** with earnings tracking
- **Configurable tier thresholds** allowing custom bonus percentages
- **Claim functionality** enabling employee-initiated payouts
- **Comprehensive payout history** with status tracking
- **Spot bonus support** for ad-hoc rewards

**Key Features:**
- Four-tier bonus system (25%, 50%, 75%, 100% score thresholds)
- Pending bonus allocation for approval workflows
- Employee self-service claim mechanism
- Category-based pool management for department budgets
- Prevents duplicate enrollments and over-distribution
- Real-time pool balance tracking
- Support for multiple bonus types (performance, claimed, spot)

**Lines of Code:** 483

### Technical Details

**Blockchain:** Stacks (Bitcoin-secured smart contracts)  
**Language:** Clarity  
**Total Contract Lines:** 917  
**Compiler:** Clarinet  
**Status:** ✅ All contracts pass `clarinet check` with warnings only

### Architecture

The two contracts work together to create a complete bonus distribution system:

1. **Performance Metric Contract** tracks employee goals and records achievements
2. **Bonus Payout Contract** uses performance scores to calculate and distribute bonuses
3. Authorized verifiers validate milestone achievements
4. Automated tier assignment based on score thresholds
5. Transparent history maintained for all actions

### Security Considerations
- Owner-only functions for sensitive operations (enrollment, pool funding)
- Verifier authorization system prevents unauthorized metric manipulation
- Balance checks prevent over-distribution
- Goal deadlines enforce time-bound performance periods
- Comprehensive error codes for debugging
- Contract pause functionality for emergency stops
- No cross-contract dependencies minimize attack surface

### Use Cases

**Sales Performance Bonuses**
- Track revenue targets, deal closures, or client acquisition
- Automatically distribute bonuses when quotas are met

**Project Delivery Rewards**
- Record project completion milestones
- Release bonuses upon verified delivery

**Quality & Efficiency Incentives**
- Monitor quality metrics, error rates, or efficiency scores
- Reward continuous improvement

**Customer Satisfaction Bonuses**
- Link payouts to NPS scores or customer reviews
- Incentivize customer-centric behavior

### Testing
Contracts validated with `clarinet check` and include TypeScript test scaffolds for comprehensive unit testing.

### Bonus Tier Structure

| Tier | Score Threshold | Typical Bonus % |
|------|----------------|-----------------|
| Bronze | 25% | 5-10% |
| Silver | 50% | 10-20% |
| Gold | 75% | 20-30% |
| Platinum | 100% | 30-50% |

*Percentages are configurable per deployment*

### Future Enhancements
- Team-based performance bonuses with shared goals
- Oracle integration for external metric verification
- Automated performance review cycles
- Multi-signature approval for large payouts
- Performance analytics dashboard
- Mobile app for real-time progress tracking

### Configuration
Both contracts are registered in `Clarinet.toml` with complete test scaffolding for development and validation.
