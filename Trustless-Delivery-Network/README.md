# On-Chain Delivery Escrow Protocol

A decentralized delivery service platform built on the Stacks blockchain with automated escrow management, real-time status tracking, driver reputation system, dispute resolution, and secure payment distribution.

## Overview

This smart contract implements a trustless delivery service platform where customers can create delivery orders, couriers can accept and fulfill them, and funds are held in escrow until successful completion. The platform includes automated payment distribution, courier performance tracking, and a comprehensive dispute resolution system.

## Key Features

### Escrow Management
- Automated fund locking upon order creation
- Secure payment distribution after delivery verification
- Protection for both customers and couriers

### Order Lifecycle
- Eight distinct order states from pending to finalized
- Real-time status progression tracking
- Verification code system for delivery confirmation
- Automatic expiration handling with refunds

### Courier Reputation System
- Cumulative rating tracking
- Average rating calculation
- Completed delivery count
- Performance metrics for informed decision-making

### Dispute Resolution
- Customer and courier dispute filing
- Administrator adjudication
- Flexible resolution options (refund or payment)
- Comprehensive activity logging

### Platform Revenue
- Configurable commission rate (2% default)
- Accumulated revenue tracking
- Administrator withdrawal functionality

## Contract Architecture

### Order States

1. PENDING (u1): Order created, awaiting courier assignment
2. ASSIGNED (u2): Courier accepted the order
3. COLLECTED (u3): Courier collected the package
4. IN_ROUTE (u4): Package in transit
5. ARRIVED (u5): Courier arrived at destination
6. FINALIZED (u6): Delivery completed and payment distributed
7. VOIDED (u7): Order cancelled or expired
8. UNDER_DISPUTE (u8): Dispute filed by customer or courier

### Data Structures

#### delivery-orders
Stores comprehensive order information including:
- Participants (customer and courier)
- Payment amounts and commission breakdown
- Location details
- Current state and timestamps
- Verification code and dispute information

#### order-escrow-holdings
Tracks funds held in escrow for each order.

#### courier-performance-metrics
Maintains courier reputation data:
- Cumulative rating scores
- Total rating submissions
- Completed delivery count

#### order-activity-log
Records all order-related activities with timestamps and metadata for audit trail.

## Constants

### Error Codes
- ERR-UNAUTHORIZED-ACCESS (u401): Caller lacks permission
- ERR-INSUFFICIENT-BALANCE (u402): Insufficient funds
- ERR-ORDER-NOT-FOUND (u404): Order does not exist
- ERR-INVALID-ORDER-STATE (u405): Invalid state transition
- ERR-DELIVERY-WINDOW-EXPIRED (u406): Delivery deadline passed
- ERR-RESOURCE-ALREADY-EXISTS (u407): Resource conflict
- ERR-INVALID-PARTICIPANT (u408): Invalid participant
- ERR-FUNDS-LOCKED (u409): Funds are locked
- ERR-DISPUTE-IN-PROGRESS (u410): Active dispute exists
- ERR-INVALID-PARAMETER (u411): Invalid input parameter

### Configuration
- platform-commission-rate: 200 (2%)
- commission-calculation-base: 10000
- maximum-delivery-window-blocks: 144 blocks
- maximum-order-identifier: 999999999
- Rating range: 1-5

## Public Functions

### initiate-delivery-order
Creates a new delivery order with escrow.

Parameters:
- payment-amount (uint): Total payment in microSTX
- collection-location (string-ascii 200): Pickup address
- destination-location (string-ascii 200): Delivery address
- secure-verification-code (string-ascii 10): Code for delivery confirmation

Returns: Order ID

### courier-accept-order
Allows a courier to accept a pending order.

Parameters:
- order-id (uint): Order identifier

Returns: Success boolean

### progress-order-state
Updates order status as delivery progresses.

Parameters:
- order-id (uint): Order identifier
- updated-state (uint): New state value

Returns: Success boolean

### finalize-delivery-with-verification
Completes delivery with verification code and distributes payment.

Parameters:
- order-id (uint): Order identifier
- submitted-code (string-ascii 10): Verification code

Returns: Success boolean

### submit-courier-rating
Allows customers to rate courier performance after delivery.

Parameters:
- order-id (uint): Order identifier
- rating-score (uint): Rating value (1-5)

Returns: Success boolean

### void-pending-order
Cancels a pending order and refunds the customer.

Parameters:
- order-id (uint): Order identifier

Returns: Success boolean

### file-order-dispute
Initiates dispute resolution process.

Parameters:
- order-id (uint): Order identifier
- dispute-rationale (string-ascii 500): Reason for dispute

Returns: Success boolean

### adjudicate-order-dispute
Administrator function to resolve disputes.

Parameters:
- order-id (uint): Order identifier
- refund-to-customer (bool): Award funds to customer if true, courier if false

Returns: Success boolean

### process-expired-order
Processes orders that exceeded delivery window and refunds customer.

Parameters:
- order-id (uint): Order identifier

Returns: Success boolean

### withdraw-accumulated-revenue
Allows administrator to withdraw platform commission.

Parameters:
- withdrawal-amount (uint): Amount to withdraw in microSTX

Returns: Success boolean

## Read-Only Functions

### fetch-order-details
Retrieves complete order information.

Parameters:
- order-id (uint): Order identifier

Returns: Optional order details

### fetch-escrow-holdings
Gets current escrow balance for an order.

Parameters:
- order-id (uint): Order identifier

Returns: Optional escrow data

### fetch-courier-statistics
Returns courier performance metrics.

Parameters:
- courier-principal (principal): Courier address

Returns: Map with average rating, count, and total deliveries

### fetch-order-activity-log
Gets total number of activity log entries for an order.

Parameters:
- order-id (uint): Order identifier

Returns: Entry count

### fetch-activity-log-entry
Retrieves specific activity log entry.

Parameters:
- order-id (uint): Order identifier
- entry-index (uint): Log entry index

Returns: Optional activity details

### fetch-platform-revenue-balance
Returns accumulated platform commission.

Returns: Revenue balance in microSTX