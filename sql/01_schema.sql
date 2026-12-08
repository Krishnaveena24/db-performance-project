CREATE DATABASE IF NOT EXISTS perfdb;
USE perfdb;

CREATE TABLE regions (
  region_id    SMALLINT     PRIMARY KEY,
  region_name  VARCHAR(50)  NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE categories (
  category_id    SMALLINT    PRIMARY KEY,
  category_name  VARCHAR(50) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE customers (
  customer_id  INT          PRIMARY KEY,
  full_name    VARCHAR(100) NOT NULL,
  email        VARCHAR(120) NOT NULL UNIQUE,
  region_id    SMALLINT     NOT NULL,
  signup_date  DATE         NOT NULL,
  segment      VARCHAR(20)  NOT NULL,
  CONSTRAINT fk_cust_region FOREIGN KEY (region_id) REFERENCES regions(region_id)
) ENGINE=InnoDB;

CREATE TABLE products (
  product_id    INT           PRIMARY KEY,
  product_name  VARCHAR(100)  NOT NULL,
  category_id   SMALLINT      NOT NULL,
  unit_price    DECIMAL(10,2) NOT NULL,
  is_active     TINYINT(1)    NOT NULL DEFAULT 1,
  CONSTRAINT fk_prod_cat FOREIGN KEY (category_id) REFERENCES categories(category_id)
) ENGINE=InnoDB;

CREATE TABLE orders (
  order_id     INT          PRIMARY KEY,
  customer_id  INT          NOT NULL,
  order_date   DATETIME     NOT NULL,
  status       VARCHAR(20)  NOT NULL,
  CONSTRAINT chk_status CHECK (status IN ('PENDING','SHIPPED','COMPLETED','CANCELLED')),
  CONSTRAINT fk_ord_cust FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
) ENGINE=InnoDB;

CREATE TABLE order_items (
  order_item_id BIGINT        AUTO_INCREMENT PRIMARY KEY,
  order_id      INT           NOT NULL,
  product_id    INT           NOT NULL,
  quantity      SMALLINT      NOT NULL CHECK (quantity > 0),
  unit_price    DECIMAL(10,2) NOT NULL,
  CONSTRAINT fk_oi_order FOREIGN KEY (order_id)   REFERENCES orders(order_id),
  CONSTRAINT fk_oi_prod  FOREIGN KEY (product_id) REFERENCES products(product_id)
) ENGINE=InnoDB;

CREATE TABLE payments (
  payment_id  BIGINT        AUTO_INCREMENT PRIMARY KEY,
  order_id    INT           NOT NULL,
  paid_at     DATETIME      NOT NULL,
  amount      DECIMAL(12,2) NOT NULL,
  method      VARCHAR(10)   NOT NULL,
  CONSTRAINT fk_pay_order FOREIGN KEY (order_id) REFERENCES orders(order_id)
) ENGINE=InnoDB;

CREATE TABLE daily_sales_summary (
  sales_date   DATE          NOT NULL,
  region_id    SMALLINT      NOT NULL,
  order_count  INT           NOT NULL,
  revenue      DECIMAL(14,2) NOT NULL,
  PRIMARY KEY (sales_date, region_id)
) ENGINE=InnoDB;
