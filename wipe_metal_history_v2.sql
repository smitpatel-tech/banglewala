-- This script will completely DELETE all history of metal purchases,
-- all history of metal given to karigars, AND all raw bangle return transactions.
-- It gives you a 100% clean slate across the entire manufacturing module.

DELETE FROM stage_transactions;
DELETE FROM karigar_metal_given;
DELETE FROM metal_purchases;
