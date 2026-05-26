-- This script will completely DELETE all history of metal purchases 
-- and all history of metal given to karigars.
-- It gives you a 100% clean slate.

DELETE FROM karigar_metal_given;
DELETE FROM metal_purchases;
