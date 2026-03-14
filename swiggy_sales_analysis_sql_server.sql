
/* =========================================================
   SWIGGY SALES ANALYSIS - SQL SERVER SCRIPT
   Data Cleaning, Star Schema, and Business Analysis
   ========================================================= */

/* ===============================
1. CREATE RAW TABLE
=================================*/

CREATE TABLE swiggy_data (
    State NVARCHAR(100),
    City NVARCHAR(100),
    Order_Date DATE,
    Day NVARCHAR(20),
    Quarter INT,
    Week INT,
    Restaurant_Name NVARCHAR(200),
    Location NVARCHAR(200),
    Category NVARCHAR(100),
    Dish_Name NVARCHAR(200),
    Food_Type NVARCHAR(50),
    Price_INR FLOAT,
    Rating FLOAT,
    Rating_Count INT
);

/* ===============================
2. DATA QUALITY CHECKS
=================================*/

-- NULL CHECK
SELECT *
FROM swiggy_data
WHERE State IS NULL
   OR City IS NULL
   OR Order_Date IS NULL
   OR Restaurant_Name IS NULL
   OR Location IS NULL
   OR Category IS NULL
   OR Dish_Name IS NULL
   OR Price_INR IS NULL
   OR Rating IS NULL
   OR Rating_Count IS NULL;

-- BLANK VALUE CHECK
SELECT *
FROM swiggy_data
WHERE LTRIM(RTRIM(State)) = ''
   OR LTRIM(RTRIM(City)) = ''
   OR LTRIM(RTRIM(Restaurant_Name)) = ''
   OR LTRIM(RTRIM(Location)) = ''
   OR LTRIM(RTRIM(Category)) = ''
   OR LTRIM(RTRIM(Dish_Name)) = '';

-- DUPLICATE DETECTION
SELECT State, City, Order_Date, Restaurant_Name, Location, Category, Dish_Name,
       Price_INR, Rating, Rating_Count, COUNT(*) AS duplicate_count
FROM swiggy_data
GROUP BY State, City, Order_Date, Restaurant_Name, Location, Category, Dish_Name,
         Price_INR, Rating, Rating_Count
HAVING COUNT(*) > 1;

/* ===============================
3. DUPLICATE REMOVAL
=================================*/

WITH cte_duplicates AS (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY State, City, Order_Date, Restaurant_Name,
               Location, Category, Dish_Name, Price_INR, Rating, Rating_Count
               ORDER BY Order_Date
           ) AS rn
    FROM swiggy_data
)
DELETE FROM cte_duplicates
WHERE rn > 1;

/* ===============================
4. STAR SCHEMA - DIMENSIONS
=================================*/

-- DATE DIMENSION
CREATE TABLE dim_date (
    date_id INT IDENTITY(1,1) PRIMARY KEY,
    Order_Date DATE,
    Year INT,
    Month INT,
    Quarter INT,
    Week INT,
    Day NVARCHAR(20)
);

INSERT INTO dim_date (Order_Date, Year, Month, Quarter, Week, Day)
SELECT DISTINCT
    Order_Date,
    YEAR(Order_Date),
    MONTH(Order_Date),
    DATEPART(QUARTER, Order_Date),
    DATEPART(WEEK, Order_Date),
    Day
FROM swiggy_data;


-- LOCATION DIMENSION
CREATE TABLE dim_location (
    location_id INT IDENTITY(1,1) PRIMARY KEY,
    State NVARCHAR(100),
    City NVARCHAR(100),
    Location NVARCHAR(200)
);

INSERT INTO dim_location (State, City, Location)
SELECT DISTINCT State, City, Location
FROM swiggy_data;


-- RESTAURANT DIMENSION
CREATE TABLE dim_restaurant (
    restaurant_id INT IDENTITY(1,1) PRIMARY KEY,
    Restaurant_Name NVARCHAR(200)
);

INSERT INTO dim_restaurant (Restaurant_Name)
SELECT DISTINCT Restaurant_Name
FROM swiggy_data;


-- CATEGORY DIMENSION
CREATE TABLE dim_category (
    category_id INT IDENTITY(1,1) PRIMARY KEY,
    Category NVARCHAR(100)
);

INSERT INTO dim_category (Category)
SELECT DISTINCT Category
FROM swiggy_data;


-- DISH DIMENSION
CREATE TABLE dim_dish (
    dish_id INT IDENTITY(1,1) PRIMARY KEY,
    Dish_Name NVARCHAR(200),
    Food_Type NVARCHAR(50)
);

INSERT INTO dim_dish (Dish_Name, Food_Type)
SELECT DISTINCT Dish_Name, Food_Type
FROM swiggy_data;


/* ===============================
5. FACT TABLE
=================================*/

CREATE TABLE fact_swiggy_orders (
    order_id INT IDENTITY(1,1) PRIMARY KEY,
    date_id INT,
    location_id INT,
    restaurant_id INT,
    category_id INT,
    dish_id INT,
    Price_INR FLOAT,
    Rating FLOAT,
    Rating_Count INT
);

INSERT INTO fact_swiggy_orders (
    date_id,
    location_id,
    restaurant_id,
    category_id,
    dish_id,
    Price_INR,
    Rating,
    Rating_Count
)
SELECT
    d.date_id,
    l.location_id,
    r.restaurant_id,
    c.category_id,
    di.dish_id,
    s.Price_INR,
    s.Rating,
    s.Rating_Count
FROM swiggy_data s
JOIN dim_date d ON s.Order_Date = d.Order_Date
JOIN dim_location l ON s.State = l.State AND s.City = l.City AND s.Location = l.Location
JOIN dim_restaurant r ON s.Restaurant_Name = r.Restaurant_Name
JOIN dim_category c ON s.Category = c.Category
JOIN dim_dish di ON s.Dish_Name = di.Dish_Name;


/* ===============================
6. BASIC KPIs
=================================*/

-- Total Orders
SELECT COUNT(*) AS total_orders
FROM fact_swiggy_orders;

-- Total Revenue (INR Millions)
SELECT SUM(Price_INR) / 1000000 AS total_revenue_million
FROM fact_swiggy_orders;

-- Average Dish Price
SELECT AVG(Price_INR) AS avg_dish_price
FROM fact_swiggy_orders;

-- Average Rating
SELECT AVG(Rating) AS avg_rating
FROM fact_swiggy_orders;


/* ===============================
7. DATE ANALYSIS
=================================*/

-- Monthly Orders
SELECT dd.Month, COUNT(*) AS total_orders
FROM fact_swiggy_orders f
JOIN dim_date dd ON f.date_id = dd.date_id
GROUP BY dd.Month
ORDER BY dd.Month;

-- Quarterly Orders
SELECT dd.Quarter, COUNT(*) AS total_orders
FROM fact_swiggy_orders f
JOIN dim_date dd ON f.date_id = dd.date_id
GROUP BY dd.Quarter
ORDER BY dd.Quarter;

-- Day of Week Analysis
SELECT dd.Day, COUNT(*) AS orders
FROM fact_swiggy_orders f
JOIN dim_date dd ON f.date_id = dd.date_id
GROUP BY dd.Day
ORDER BY orders DESC;


/* ===============================
8. LOCATION ANALYSIS
=================================*/

-- Top 10 Cities by Orders
SELECT TOP 10 dl.City, COUNT(*) AS total_orders
FROM fact_swiggy_orders f
JOIN dim_location dl ON f.location_id = dl.location_id
GROUP BY dl.City
ORDER BY total_orders DESC;

-- Revenue by State
SELECT dl.State, SUM(Price_INR) AS revenue
FROM fact_swiggy_orders f
JOIN dim_location dl ON f.location_id = dl.location_id
GROUP BY dl.State
ORDER BY revenue DESC;


/* ===============================
9. FOOD PERFORMANCE
=================================*/

-- Top Restaurants
SELECT TOP 10 dr.Restaurant_Name, COUNT(*) AS total_orders
FROM fact_swiggy_orders f
JOIN dim_restaurant dr ON f.restaurant_id = dr.restaurant_id
GROUP BY dr.Restaurant_Name
ORDER BY total_orders DESC;

-- Top Categories
SELECT dc.Category, COUNT(*) AS total_orders
FROM fact_swiggy_orders f
JOIN dim_category dc ON f.category_id = dc.category_id
GROUP BY dc.Category
ORDER BY total_orders DESC;

-- Most Ordered Dishes
SELECT TOP 10 dd.Dish_Name, COUNT(*) AS orders
FROM fact_swiggy_orders f
JOIN dim_dish dd ON f.dish_id = dd.dish_id
GROUP BY dd.Dish_Name
ORDER BY orders DESC;


/* ===============================
10. CUSTOMER SPENDING BUCKETS
=================================*/

SELECT
CASE
    WHEN Price_INR < 100 THEN 'Under 100'
    WHEN Price_INR BETWEEN 100 AND 199 THEN '100-199'
    WHEN Price_INR BETWEEN 200 AND 299 THEN '200-299'
    WHEN Price_INR BETWEEN 300 AND 499 THEN '300-499'
    ELSE '500+'
END AS spending_bucket,
COUNT(*) AS total_orders
FROM fact_swiggy_orders
GROUP BY
CASE
    WHEN Price_INR < 100 THEN 'Under 100'
    WHEN Price_INR BETWEEN 100 AND 199 THEN '100-199'
    WHEN Price_INR BETWEEN 200 AND 299 THEN '200-299'
    WHEN Price_INR BETWEEN 300 AND 499 THEN '300-499'
    ELSE '500+'
END
ORDER BY total_orders DESC;


/* ===============================
11. RATING DISTRIBUTION
=================================*/

SELECT Rating, COUNT(*) AS total_dishes
FROM fact_swiggy_orders
GROUP BY Rating
ORDER BY Rating;
