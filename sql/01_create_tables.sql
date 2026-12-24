CREATE DATABASE ecommerce_rto;

USE ecommerce_rto;

CREATE TABLE customers (
    customer_id VARCHAR(10) PRIMARY KEY,
    gender      VARCHAR(10),
    age         INT,
    signup_date DATE,
    home_city   VARCHAR(30)
);

CREATE TABLE products (
    product_id   VARCHAR(10) PRIMARY KEY,
    product_name VARCHAR(60),
    category     VARCHAR(30),
    brand        VARCHAR(30),
    cost_price   DECIMAL(10,2),
    mrp          DECIMAL(10,2)
);

CREATE TABLE orders (
    order_id               VARCHAR(12) PRIMARY KEY,
    order_date             DATE,
    customer_id            VARCHAR(10),
    product_id             VARCHAR(10),
    quantity               INT,
    unit_price             DECIMAL(10,2),
    discount_pct           DECIMAL(5,2),
    order_value            DECIMAL(12,2),
    payment_mode           VARCHAR(20),
    sales_channel          VARCHAR(20),
    ship_city              VARCHAR(30),
    ship_state             VARCHAR(30),
    pincode                CHAR(6),
    courier_partner        VARCHAR(30),
    promised_delivery_days INT,
    delivery_date          DATE,
    order_status           VARCHAR(20),
    return_reason          VARCHAR(30),
    forward_shipping_cost  DECIMAL(8,2),
    return_shipping_cost   DECIMAL(8,2),
    delivery_date_invalid  BOOLEAN,
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    FOREIGN KEY (product_id)  REFERENCES products(product_id)
);

SHOW TABLES;