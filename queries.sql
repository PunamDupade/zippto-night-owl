CREATE DATABASE zippto;
USE zippto;

SELECT * FROM orders_clean;

SELECT count(*) FROM orders_raw;

-- 1- How many delivered orders are there after cleaning (all 16 weeks)?
SELECT COUNT(*) FROM orders_clean Where status = 'DELIVERED';

SELECT COUNT(*) FROM orders_raw
WHERE source_system = 'legacy_pos';

SELECT SUM(is_night) FROM orders_clean;


-- Q3 What share of orders since launch are night orders (%)?
SELECT ROUND(100*SUM(is_night)/count(*),2) AS night_percentage
FROM orders_clean
WHERE status = 'DELIVERED' AND created_ist>='2026-09-28 00:00:00';

-- Q4. Average order value of night and day orders
SELECT is_night, round(avg(gmv),2) FROM orders_clean
WHERE status = 'DELIVERED' AND created_ist>='2026-09-28 00:00:00'
GROUP BY is_night;

-- Q5. On-time % of night and day orders
SELECT is_night, round(100* avg(case when delivered_minutes<=promised_minutes then 1 else 0 end),2) as on_time_del
FROM orders_clean
WHERE status = 'DELIVERED' AND created_ist>='2026-09-28 00:00:00'
GROUP BY is_night;

-- extra
SELECT city, sum(gmv)
FROM orders_clean
GROUP BY city
ORDER BY sum(gmv) desc;

SELECT * FROM orders_clean;
SELECT * FROM cost_rider_by_hour;
SELECT * FROM stores;

-- Q2What is the net GMV (GMV minus refunds) by city since launch? Rank the cities.
CREATE INDEX idx_order_id ON orders_clean (order_id(20));

SELECT o.city, ROUND(sum(o.gmv + COALESCE(r.gmv,0)),2) AS net_gmv
FROM orders_clean AS o
LEFT join orders_clean AS r
ON r.order_id = CONCAT(o.order_id,'-R')
WHERE O.status = 'DELIVERED' AND o.created_ist >= '2026-09-28 00:00:00'
GROUP BY o.city
ORDER BY net_gmv DESC;

-- extra 
select count(distinct DATE(created_ist)) FROM orders_clean
         where status='DELIVERED' AND created_ist>='2026-09-28' and is_night = 1; -- total night day

SELECT 2300*(SELECT COUNT(*) FROM stores WHERE night_enabled= 1)*(select count(distinct DATE(created_ist)) FROM orders_clean
         where status='DELIVERED' AND created_ist>='2026-09-28' and is_night = 1) as store_cost;

SELECT o.is_night, count(*) as orders,
         ROUND(sum(0.22*(o.gmv-o.discount)+ o.delivery_fee-c.rider_cost_per_order-7)) AS margin_befor_store
         FROM orders_clean o
         join cost_rider_by_hour c
         on c.hour = hour(o.created_ist)
         WHERE o.status = 'DELIVERED' AND o.created_ist>='2026-09-28 00:00:00'
         GROUP BY o.is_night;
         
-- Q6 What is the contribution margin per order for night and for day orders since launch (net revenue after discounts, minus rider cost,
-- packaging and night store cost, including store-nights with no orders)?
with s AS(
         SELECT o.is_night, count(*) as orders,
         ROUND(sum(0.22*(o.gmv-o.discount)+ o.delivery_fee-c.rider_cost_per_order-7)) AS margin_befor_store
         FROM orders_clean o
         join cost_rider_by_hour c
         on c.hour = hour(o.created_ist)
         WHERE o.status = 'DELIVERED' AND o.created_ist>='2026-09-28 00:00:00'
         GROUP BY o.is_night
), m AS (
         SELECT 2300*(SELECT COUNT(*) FROM stores WHERE night_enabled= 1)*(select count(distinct DATE(created_ist)) FROM orders_clean
         where status='DELIVERED' AND created_ist>='2026-09-28') AS store_cost
)
SELECT s.is_night, s.orders, 
       ROUND((margin_befor_store-IF(is_night = 1, store_cost,0))/s.orders,2) AS margin_per_order
       FROM m 
       CROSS JOIN s;
       
-- Q7Which city has the most negative contribution margin per night order?       
with m AS(
       SELECT o.city, count(*) AS orders,
       ROUND(SUM(0.22*(o.gmv-o.discount)+o.delivery_fee-c.rider_cost_per_order-7),2) AS money
       FROM orders_clean o
       join cost_rider_by_hour c
       on c.hour = hour(o.created_ist)
       WHERE O.STATUS = 'DELIVERED' AND o.created_ist >='2026-09-28 00:00:00' AND o.is_night = 1
       GROUP BY o.city
), s AS (
       SELECT CITY, COUNT(*)*2300*56 AS store_cost
       FROM stores
       WHERE night_enabled = 1
       GROUP BY city
)
SELECT m.city, m.orders, ROUND((m.money-s.store_cost)/m.orders,2) as margin_per_city
FROM m join s on s.city = m.city
order by margin_per_city;

-- Q8 What is the night repeat rate: of customers with at least one night order since launch, what % placed 2 or more?
with o AS (SELECT customer_id, count(*) as total_orders
FROM orders_clean
WHERE status = 'DELIVERED' AND created_ist >= '2026-09-28 00:00:00' and is_night = 1
GROUP BY customer_id)
SELECT COUNT(*) AS night_customers,
SUM(total_orders>=2) as repeted_customers,
ROUND(100*SUM(total_orders>=2)/count(*),2) as repeted_rate
from o;

-- Q9 What is the refund rate (refunded GMV as % of GMV) for night and for day orders since launch?
select o.is_night, ROUND((100*SUM(-COALESCE(r.gmv,0))/sum(o.gmv)),2) as refunded_total
FROM orders_clean as o
left join orders_clean as r
ON r.order_id = concat(o.order_id,'-R')
WHERE o.status = 'DELIVERED' AND o.created_ist>='2026-09-28 00:00:00' 
GROUP BY o.is_night;

-- Q12Experiment: how many night orders per assigned user did the free-delivery group and the control group place since launch, and what is the % lift?
SELECT * FROM experiment_assignment;
WITH g AS (
  SELECT e.experiment_group,
         COUNT(DISTINCT e.customer_id) AS users,
         COUNT(o.order_id) AS night_orders,
         COUNT(o.order_id) / COUNT(DISTINCT e.customer_id) AS per_user
  FROM experiment_assignment e
  LEFT JOIN orders_clean o
         ON o.customer_id = e.customer_id
        AND o.status = 'DELIVERED'
        AND o.is_night = 1
        AND o.created_ist >= '2026-09-28 00:00:00'
  GROUP BY e.experiment_group
)
SELECT * FROM g;

-- Q10. Duplicate order rows removed
SELECT COUNT(*) - COUNT(DISTINCT order_id) AS duplicate_rows FROM orders_raw;

-- Q11. Raw rows with timestamps in UTC
SELECT COUNT(*) AS utc_rows FROM orders_raw WHERE source_system = 'legacy_pos';










 
