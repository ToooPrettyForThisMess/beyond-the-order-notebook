-- Preview the orders dataset

SELECT *
FROM public.talabat_orders;

/*--------------------------------------------------------*/

-- Q1. Which items are ordered most frequently?

SELECT
    "Item_Name",
    COUNT(DISTINCT "Order_ID") AS total_orders
FROM public.talabat_orders
GROUP BY "Item_Name"
ORDER BY total_orders DESC;

/*--------------------------------------------------------*/

-- Q2. Which cities have the highest number of orders?

SELECT
    "City",
    COUNT(DISTINCT "Order_ID") AS total_orders
FROM public.talabat_orders
GROUP BY "City"
ORDER BY total_orders DESC;

/*--------------------------------------------------------*/

-- Q3. What is the distribution of order quantities?

SELECT
    "Quantity",
    COUNT(DISTINCT "Order_ID") AS total_orders
FROM public.talabat_orders
GROUP BY "Quantity"
ORDER BY "Quantity";

/*--------------------------------------------------------*/

-- Q4. Which items generate the highest total order value?

SELECT
    "Item_Name",
    ROUND(SUM("Total_Price")::numeric, 2) AS total_order_value
FROM public.talabat_orders
GROUP BY "Item_Name"
ORDER BY total_order_value DESC;

/*--------------------------------------------------------*/

-- Q5. Which cities generate the highest total order value?

SELECT
    "City",
    ROUND(SUM("Total_Price")::numeric, 2) AS total_order_value
FROM public.talabat_orders
GROUP BY "City"
ORDER BY total_order_value DESC;

/*--------------------------------------------------------*/

-- Q6. Which restaurants generate the highest total order value?

SELECT
    "Restaurant_ID",
    ROUND(SUM("Total_Price")::numeric, 2) AS total_order_value
FROM public.talabat_orders
GROUP BY "Restaurant_ID"
ORDER BY total_order_value DESC;

/*--------------------------------------------------------*/

-- Q7. Which vehicle types have the shortest average delivery duration?

SELECT
    d."Driver_Vehicle",
    COUNT(DISTINCT o."Order_ID") AS total_deliveries,
    ROUND(AVG(o."Delivery_Duration_Minutes"), 2) AS avg_delivery_minutes
FROM public.talabat_orders AS o
JOIN public."Drivers" AS d
    ON o."Driver_ID" = d."Driver_ID"
WHERE LOWER(TRIM(o."Order_Status")) = 'delivered'
    AND o."Delivery_Duration_Minutes" > 0
GROUP BY d."Driver_Vehicle"
ORDER BY avg_delivery_minutes ASC;

/*--------------------------------------------------------*/

-- Q8. What is the distribution of orders across traffic levels?

SELECT
    "Traffic_Level",
    COUNT(DISTINCT "Order_ID") AS total_orders
FROM public.talabat_orders
GROUP BY "Traffic_Level"
ORDER BY total_orders DESC;

/*--------------------------------------------------------*/

-- Q9. What is the distribution of orders across driver availability levels?

SELECT
    "Driver_Availability",
    COUNT(DISTINCT "Order_ID") AS total_orders
FROM public.talabat_orders
GROUP BY "Driver_Availability"
ORDER BY total_orders DESC;

/*--------------------------------------------------------*/
-- Q10. How many drivers?
SELECT
    COUNT(DISTINCT "Driver_ID") AS total_drivers
FROM public.talabat_orders
/*--------------------------------------------------------*/
-- Q11. How many drivers operate in each city?
WITH driver_city_orders AS (
    SELECT
        "Driver_ID",
        "City",
        COUNT(DISTINCT "Order_ID") AS total_orders
    FROM public.talabat_orders
    WHERE "Driver_ID" IS NOT NULL
        AND "City" IS NOT NULL
    GROUP BY "Driver_ID", "City"
),

ranked_cities AS (
    SELECT
        "Driver_ID",
        "City",
        total_orders,
        ROW_NUMBER() OVER (
            PARTITION BY "Driver_ID"
            ORDER BY total_orders DESC, "City"
        ) AS city_rank
    FROM driver_city_orders
)

SELECT
    "City",
    COUNT(DISTINCT "Driver_ID") AS total_drivers
FROM ranked_cities
WHERE city_rank = 1
GROUP BY "City"
ORDER BY total_drivers DESC;

/*--------------------------------------------------------*/

/*--------------------------------------------------------*/
--Q1. What are the overall operational KPIs?
SELECT
    COUNT(DISTINCT "Order_ID") AS total_orders,
    COUNT(DISTINCT "User_ID") AS total_customers,
    COUNT(DISTINCT "Driver_ID") AS total_drivers,
    COUNT(DISTINCT "Restaurant_ID") AS total_restaurants,
    COUNT(DISTINCT "City") AS total_cities,
    SUM("Quantity") AS total_items_ordered
FROM public.talabat_orders;
/*--------------------------------------------------------*/
--Q2. What are the order completion and cancellation rates?
SELECT
    LOWER(TRIM("Order_Status")) AS order_status,
    COUNT(DISTINCT "Order_ID") AS total_orders,
    ROUND(
        COUNT(DISTINCT "Order_ID") * 100.0 /
        NULLIF(
            (SELECT COUNT(DISTINCT "Order_ID")
             FROM public.talabat_orders), 0
        ), 2
    ) AS percentage
FROM public.talabat_orders
GROUP BY LOWER(TRIM("Order_Status"))
ORDER BY total_orders DESC;
/*--------------------------------------------------------*/
--Q3. Which cities generate the highest demand and delivered order value?
SELECT
    "City",
    COUNT(DISTINCT "Order_ID") AS total_orders,
    COUNT(DISTINCT "User_ID") AS unique_customers,

    ROUND(
        SUM(
            CASE
                WHEN LOWER(TRIM("Order_Status")) = 'delivered'
                THEN "Total_Price"
                ELSE 0
            END
        )::numeric, 2
    ) AS delivered_order_value,

    ROUND(
        AVG("Total_Price")::numeric, 2
    ) AS average_order_value

FROM public.talabat_orders
GROUP BY "City"
ORDER BY total_orders DESC;
/*--------------------------------------------------------*/
--Q4. What are the peak ordering hours?
SELECT
    "Order_hour" AS order_hour,
    COUNT(DISTINCT "Order_ID") AS total_orders,

    ROUND(
        COUNT(DISTINCT "Order_ID") * 100.0 /
        NULLIF(
            (SELECT COUNT(DISTINCT "Order_ID")
             FROM public.talabat_orders), 0
        ), 2
    ) AS demand_percentage

FROM public.talabat_orders
GROUP BY "Order_hour"
ORDER BY total_orders DESC;
/*--------------------------------------------------------*/
--Q5. What are the top three peak ordering hours in each city?
WITH hourly_demand AS (
    SELECT
        "City",
        "Order_hour",
        COUNT(DISTINCT "Order_ID") AS total_orders
    FROM public.talabat_orders
    GROUP BY "City", "Order_hour"
),

ranked_hours AS (
    SELECT *,
        DENSE_RANK() OVER (
            PARTITION BY "City"
            ORDER BY total_orders DESC
        ) AS hour_rank
    FROM hourly_demand
)

SELECT *
FROM ranked_hours
WHERE hour_rank <= 3
ORDER BY "City", hour_rank;
/*--------------------------------------------------------*/
--Q6. How does demand change throughout the month?
WITH daily_orders AS (
    SELECT
        MAKE_DATE(
            "Order_year"::integer,
            "Order_month"::integer,
            "Order_day"::integer
        ) AS order_date,

        COUNT(DISTINCT "Order_ID") AS total_orders

    FROM public.talabat_orders
    GROUP BY order_date
),

previous_day AS (
    SELECT *,
        LAG(total_orders) OVER (
            ORDER BY order_date
        ) AS previous_day_orders,

        LAG(order_date) OVER (
            ORDER BY order_date
        ) AS previous_order_date

    FROM daily_orders
)

SELECT
    order_date,
    total_orders,
    previous_day_orders,

    CASE
        WHEN order_date - previous_order_date = 1
        THEN ROUND(
            (total_orders - previous_day_orders)
            * 100.0 /
            NULLIF(previous_day_orders, 0), 2
        )
    END AS daily_growth_pct

FROM previous_day
ORDER BY order_date;
/*--------------------------------------------------------*/
--Q7. Which cities and hours experience the highest demand relative to observed drivers?
WITH daily_hourly_workload AS (
    SELECT
        "City",
        "Order_year",
        "Order_month",
        "Order_day",
        "Order_hour",

        COUNT(DISTINCT "Order_ID") AS total_orders,
        COUNT(DISTINCT "Driver_ID") AS observed_drivers

    FROM public.talabat_orders
    GROUP BY
        "City",
        "Order_year",
        "Order_month",
        "Order_day",
        "Order_hour"
)

SELECT
    "City",
    "Order_hour",

    SUM(total_orders) AS total_orders,

    ROUND(
        AVG(observed_drivers), 2
    ) AS avg_observed_drivers,

    ROUND(
        SUM(total_orders)::numeric /
        NULLIF(SUM(observed_drivers), 0), 2
    ) AS orders_per_driver_hour

FROM daily_hourly_workload
GROUP BY "City", "Order_hour"
ORDER BY orders_per_driver_hour DESC NULLS LAST;
/*--------------------------------------------------------*/
--Q8. Which cities have the best and worst delivery performance?
SELECT
    "City",

    COUNT(DISTINCT "Order_ID") AS completed_deliveries,

    ROUND(
        AVG("Delivery_Duration_Minutes"), 2
    ) AS avg_delivery_minutes,

    ROUND(
        AVG("Delivery_Distance_km")::numeric, 2
    ) AS avg_distance_km,

    MIN("Delivery_Duration_Minutes") AS fastest_delivery,

    MAX("Delivery_Duration_Minutes") AS slowest_delivery

FROM public.talabat_orders

WHERE LOWER(TRIM("Order_Status")) = 'delivered'
    AND "Delivery_Duration_Minutes" > 0

GROUP BY "City"
ORDER BY avg_delivery_minutes DESC;
/*--------------------------------------------------------*/
--Q9. What percentage of orders are delivered within the target delivery time?
SELECT
    "City",

    COUNT(DISTINCT "Order_ID") AS completed_orders,

    COUNT(
        CASE
            WHEN "Delivery_Duration_Minutes" <= 45
            THEN 1
        END
    ) AS within_target_orders,

    COUNT(
        CASE
            WHEN "Delivery_Duration_Minutes" > 45
            THEN 1
        END
    ) AS delayed_orders,

    ROUND(
        AVG(
            CASE
                WHEN "Delivery_Duration_Minutes" <= 45
                THEN 100.0
                ELSE 0
            END
        ), 2
    ) AS within_target_pct,

    ROUND(
        AVG(
            CASE
                WHEN "Delivery_Duration_Minutes" > 45
                THEN 100.0
                ELSE 0
            END
        ), 2
    ) AS delay_rate_pct

FROM public.talabat_orders

WHERE LOWER(TRIM("Order_Status")) = 'delivered'
    AND "Delivery_Duration_Minutes" > 0

GROUP BY "City"
ORDER BY within_target_pct DESC;
/*--------------------------------------------------------*/
--Q10. How does delivery distance affect delivery duration?
WITH distance_categories AS (
    SELECT *,
        CASE
            WHEN "Delivery_Distance_km" <= 3
                THEN 'Short'
            WHEN "Delivery_Distance_km" <= 7
                THEN 'Medium'
            ELSE 'Long'
        END AS distance_category

    FROM public.talabat_orders

    WHERE LOWER(TRIM("Order_Status")) = 'delivered'
        AND "Delivery_Distance_km" > 0
        AND "Delivery_Duration_Minutes" > 0
)

SELECT
    distance_category,

    COUNT(DISTINCT "Order_ID") AS total_deliveries,

    ROUND(
        AVG("Delivery_Distance_km")::numeric, 2
    ) AS avg_distance_km,

    ROUND(
        AVG("Delivery_Duration_Minutes"), 2
    ) AS avg_delivery_minutes,

    ROUND(
        AVG(
            CASE
                WHEN "Delivery_Duration_Minutes" > 45
                THEN 100.0
                ELSE 0
            END
        ), 2
    ) AS delay_rate_pct

FROM distance_categories
GROUP BY distance_category
ORDER BY avg_distance_km;
/*--------------------------------------------------------*/
--Q11. How do traffic conditions affect delivery performance?
SELECT
    "Traffic_Level",

    COUNT(DISTINCT "Order_ID") AS total_deliveries,

    ROUND(
        AVG("Delivery_Duration_Minutes"), 2
    ) AS avg_delivery_minutes,

    ROUND(
        AVG("Delivery_Distance_km")::numeric, 2
    ) AS avg_distance_km,

    ROUND(
        AVG(
            CASE
                WHEN "Delivery_Duration_Minutes" > 45
                THEN 100.0
                ELSE 0
            END
        ), 2
    ) AS delayed_delivery_pct

FROM public.talabat_orders

WHERE LOWER(TRIM("Order_Status")) = 'delivered'
    AND "Delivery_Duration_Minutes" > 0

GROUP BY "Traffic_Level"
ORDER BY avg_delivery_minutes DESC;
/*--------------------------------------------------------*/
--Q12. What are the median and 90th percentile delivery times in each city?
SELECT
    "City",

    COUNT(DISTINCT "Order_ID") AS total_deliveries,

    ROUND(
        AVG("Delivery_Duration_Minutes"), 2
    ) AS average_delivery_time,

    ROUND(
        PERCENTILE_CONT(0.5) WITHIN GROUP (
            ORDER BY "Delivery_Duration_Minutes"
        )::numeric, 2
    ) AS median_delivery_time,

    ROUND(
        PERCENTILE_CONT(0.9) WITHIN GROUP (
            ORDER BY "Delivery_Duration_Minutes"
        )::numeric, 2
    ) AS p90_delivery_time,

    ROUND(
        STDDEV("Delivery_Duration_Minutes"), 2
    ) AS delivery_time_stddev

FROM public.talabat_orders

WHERE LOWER(TRIM("Order_Status")) = 'delivered'
    AND "Delivery_Duration_Minutes" > 0

GROUP BY "City"
ORDER BY p90_delivery_time DESC;
/*--------------------------------------------------------*/
--Q13. Which vehicle types have the best overall performance?
SELECT
    d."Driver_Vehicle" AS vehicle_type,

    COUNT(DISTINCT o."Driver_ID") AS total_drivers,

    COUNT(DISTINCT o."Order_ID") AS completed_deliveries,

    ROUND(
        AVG(o."Delivery_Duration_Minutes"), 2
    ) AS avg_delivery_minutes,

    ROUND(
        AVG(o."Delivery_Distance_km")::numeric, 2
    ) AS avg_distance_km,

    ROUND(
        SUM(o."Delivery_Distance_km")::numeric, 2
    ) AS total_distance_km,

    ROUND(
        SUM(o."Delivery_Distance_km")::numeric * 60 /
        NULLIF(SUM(o."Delivery_Duration_Minutes"), 0),
        2
    ) AS effective_delivery_speed_kmh

FROM public.talabat_orders AS o

JOIN public."Drivers" AS d
    ON o."Driver_ID" = d."Driver_ID"

WHERE LOWER(TRIM(o."Order_Status")) = 'delivered'
    AND o."Delivery_Distance_km" > 0
    AND o."Delivery_Duration_Minutes" > 0

GROUP BY d."Driver_Vehicle"
ORDER BY avg_delivery_minutes;
/*--------------------------------------------------------*/
--Q14. Which vehicle type performs best for each delivery distance category?
WITH distance_categories AS (
    SELECT
        o."Order_ID",
        o."Delivery_Duration_Minutes",
        o."Delivery_Distance_km",
        d."Driver_Vehicle",

        CASE
            WHEN o."Delivery_Distance_km" <= 3
                THEN 'Short'
            WHEN o."Delivery_Distance_km" <= 7
                THEN 'Medium'
            ELSE 'Long'
        END AS distance_category

    FROM public.talabat_orders AS o

    JOIN public."Drivers" AS d
        ON o."Driver_ID" = d."Driver_ID"

    WHERE LOWER(TRIM(o."Order_Status")) = 'delivered'
        AND o."Delivery_Distance_km" > 0
        AND o."Delivery_Duration_Minutes" > 0
),

vehicle_performance AS (
    SELECT
        distance_category,
        "Driver_Vehicle",

        COUNT(DISTINCT "Order_ID") AS total_deliveries,

        AVG("Delivery_Duration_Minutes")
            AS avg_delivery_time

    FROM distance_categories

    GROUP BY
        distance_category,
        "Driver_Vehicle"

    HAVING COUNT(DISTINCT "Order_ID") >= 30
)

SELECT
    distance_category,
    "Driver_Vehicle",
    total_deliveries,

    ROUND(avg_delivery_time, 2) AS avg_delivery_time,

    DENSE_RANK() OVER (
        PARTITION BY distance_category
        ORDER BY avg_delivery_time
    ) AS vehicle_rank

FROM vehicle_performance
ORDER BY
    CASE distance_category
        WHEN 'Short' THEN 1
        WHEN 'Medium' THEN 2
        ELSE 3
    END,
    vehicle_rank;
/*--------------------------------------------------------*/
--Q15. Which vehicle types are most affected by traffic?
SELECT
    d."Driver_Vehicle" AS vehicle_type,
    o."Traffic_Level",

    COUNT(DISTINCT o."Order_ID") AS completed_deliveries,

    ROUND(
        AVG(o."Delivery_Duration_Minutes"), 2
    ) AS avg_delivery_minutes,

    ROUND(
        AVG(o."Delivery_Distance_km")::numeric, 2
    ) AS avg_distance_km,

    ROUND(
        AVG(
            CASE
                WHEN o."Delivery_Duration_Minutes" > 45
                THEN 100.0
                ELSE 0
            END
        ), 2
    ) AS delay_rate_pct

FROM public.talabat_orders AS o

JOIN public."Drivers" AS d
    ON o."Driver_ID" = d."Driver_ID"

WHERE LOWER(TRIM(o."Order_Status")) = 'delivered'
    AND o."Delivery_Duration_Minutes" > 0

GROUP BY
    d."Driver_Vehicle",
    o."Traffic_Level"

HAVING COUNT(DISTINCT o."Order_ID") >= 30

ORDER BY
    vehicle_type,
    avg_delivery_minutes;
/*--------------------------------------------------------*/
--Q16. Which drivers have the highest delivery productivity?
SELECT
    o."Driver_ID",
    d."Driver_Vehicle",

    COUNT(DISTINCT o."Order_ID") AS completed_orders,

    COUNT(
        DISTINCT MAKE_DATE(
            o."Order_year"::integer,
            o."Order_month"::integer,
            o."Order_day"::integer
        )
    ) AS active_days,

    ROUND(
        COUNT(DISTINCT o."Order_ID") * 1.0 /
        NULLIF(
            COUNT(
                DISTINCT MAKE_DATE(
                    o."Order_year"::integer,
                    o."Order_month"::integer,
                    o."Order_day"::integer
                )
            ), 0
        ), 2
    ) AS deliveries_per_active_day,

    ROUND(
        AVG(o."Delivery_Duration_Minutes"), 2
    ) AS avg_delivery_minutes,

    ROUND(
        SUM(o."Delivery_Distance_km")::numeric, 2
    ) AS total_distance_km

FROM public.talabat_orders AS o

JOIN public."Drivers" AS d
    ON o."Driver_ID" = d."Driver_ID"

WHERE LOWER(TRIM(o."Order_Status")) = 'delivered'

GROUP BY
    o."Driver_ID",
    d."Driver_Vehicle"

HAVING COUNT(DISTINCT o."Order_ID") >= 10

ORDER BY deliveries_per_active_day DESC NULLS LAST
LIMIT 20;
/*--------------------------------------------------------*/
--Q17. Which drivers perform above or below their city benchmark?
WITH city_benchmark AS (
    SELECT
        "City",

        AVG("Delivery_Duration_Minutes")
            AS city_avg_time

    FROM public.talabat_orders

    WHERE LOWER(TRIM("Order_Status")) = 'delivered'
        AND "Delivery_Duration_Minutes" > 0

    GROUP BY "City"
),

driver_performance AS (
    SELECT
        o."Driver_ID",
        o."City",
        d."Driver_Vehicle",

        COUNT(DISTINCT o."Order_ID")
            AS completed_orders,

        AVG(o."Delivery_Duration_Minutes")
            AS driver_avg_time

    FROM public.talabat_orders AS o

    JOIN public."Drivers" AS d
        ON o."Driver_ID" = d."Driver_ID"

    WHERE LOWER(TRIM(o."Order_Status")) = 'delivered'
        AND o."Delivery_Duration_Minutes" > 0

    GROUP BY
        o."Driver_ID",
        o."City",
        d."Driver_Vehicle"

    HAVING COUNT(DISTINCT o."Order_ID") >= 10
)

SELECT
    d."Driver_ID",
    d."City",
    d."Driver_Vehicle",
    d.completed_orders,

    ROUND(d.driver_avg_time, 2) AS driver_avg_time,

    ROUND(c.city_avg_time, 2) AS city_avg_time,

    ROUND(
        d.driver_avg_time - c.city_avg_time, 2
    ) AS time_difference,

    ROUND(
        (d.driver_avg_time - c.city_avg_time)
        * 100.0 /
        NULLIF(c.city_avg_time, 0), 2
    ) AS deviation_pct,

    CASE
        WHEN d.driver_avg_time < c.city_avg_time
            THEN 'Faster than Benchmark'

        WHEN d.driver_avg_time > c.city_avg_time
            THEN 'Slower than Benchmark'

        ELSE 'At Benchmark'
    END AS performance_category

FROM driver_performance AS d

JOIN city_benchmark AS c
    ON d."City" = c."City"

ORDER BY time_difference DESC;
/*--------------------------------------------------------*/
--Q18. Which operational conditions are associated with the highest cancellation rates?
SELECT
    "City",
    "Traffic_Level",
    "Driver_Availability",

    COUNT(DISTINCT "Order_ID") AS total_orders,

    COUNT(
        DISTINCT CASE
            WHEN LOWER(TRIM("Order_Status")) = 'cancelled'
            THEN "Order_ID"
        END
    ) AS cancelled_orders,

    ROUND(
        COUNT(
            DISTINCT CASE
                WHEN LOWER(TRIM("Order_Status")) = 'cancelled'
                THEN "Order_ID"
            END
        ) * 100.0 /
        NULLIF(COUNT(DISTINCT "Order_ID"), 0),
        2
    ) AS cancellation_rate_pct

FROM public.talabat_orders

GROUP BY
    "City",
    "Traffic_Level",
    "Driver_Availability"

HAVING COUNT(DISTINCT "Order_ID") >= 30

ORDER BY cancellation_rate_pct DESC;
/*--------------------------------------------------------*/
--Q19. What is the financial impact of cancelled orders, and what could be recovered by reducing cancellations?
WITH cancellation_impact AS (
    SELECT
        "City",

        COUNT(DISTINCT "Order_ID")
            AS cancelled_orders,

        SUM("Total_Price")::numeric
            AS cancelled_order_value

    FROM public.talabat_orders

    WHERE LOWER(TRIM("Order_Status")) = 'cancelled'

    GROUP BY "City"
)

SELECT
    "City",
    cancelled_orders,

    ROUND(cancelled_order_value, 2)
        AS cancelled_order_value,

    ROUND(
        cancelled_order_value * 0.10, 2
    ) AS potential_recovery_10_pct,

    ROUND(
        cancelled_order_value * 0.20, 2
    ) AS potential_recovery_20_pct,

    ROUND(
        cancelled_order_value * 0.30, 2
    ) AS potential_recovery_30_pct

FROM cancellation_impact
ORDER BY cancelled_order_value DESC;
/*--------------------------------------------------------*/
--Q20. Which cities should management prioritize for logistics improvement?
WITH city_kpis AS (
    SELECT
        "City",

        COUNT(DISTINCT "Order_ID") AS total_orders,

        AVG(
            CASE
                WHEN LOWER(TRIM("Order_Status")) = 'delivered'
                    AND "Delivery_Duration_Minutes" > 0
                THEN "Delivery_Duration_Minutes"
            END
        ) AS avg_delivery_time,

        COUNT(
            DISTINCT CASE
                WHEN LOWER(TRIM("Order_Status")) = 'cancelled'
                THEN "Order_ID"
            END
        ) * 100.0 /
        NULLIF(COUNT(DISTINCT "Order_ID"), 0)
            AS cancellation_rate,

        AVG(
            CASE
                WHEN LOWER(TRIM("Order_Status")) = 'delivered'
                    AND "Delivery_Duration_Minutes" > 0
                THEN
                    CASE
                        WHEN "Delivery_Duration_Minutes" > 45
                        THEN 100.0
                        ELSE 0
                    END
            END
        ) AS delay_rate

    FROM public.talabat_orders

    GROUP BY "City"
),

city_ranking AS (
    SELECT *,
        RANK() OVER (
            ORDER BY total_orders DESC
        ) AS demand_rank,

        RANK() OVER (
            ORDER BY avg_delivery_time DESC
        ) AS delivery_rank,

        RANK() OVER (
            ORDER BY cancellation_rate DESC
        ) AS cancellation_rank,

        RANK() OVER (
            ORDER BY delay_rate DESC
        ) AS delay_rank

    FROM city_kpis

    WHERE avg_delivery_time IS NOT NULL
        AND delay_rate IS NOT NULL
),

priority_scoring AS (
    SELECT *,
        ROUND(
            demand_rank * 0.20 +
            delivery_rank * 0.25 +
            cancellation_rank * 0.30 +
            delay_rank * 0.25,
            2
        ) AS priority_score

    FROM city_ranking
)

SELECT
    "City",
    total_orders,

    ROUND(avg_delivery_time, 2)
        AS avg_delivery_time,

    ROUND(cancellation_rate, 2)
        AS cancellation_rate_pct,

    ROUND(delay_rate, 2)
        AS delay_rate_pct,

    demand_rank,
    delivery_rank,
    cancellation_rank,
    delay_rank,
    priority_score,

    DENSE_RANK() OVER (
        ORDER BY priority_score ASC
    ) AS improvement_priority

FROM priority_scoring
ORDER BY improvement_priority;




