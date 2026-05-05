create database ElectronicCommerce;
use ElectronicCommerce;
create table customers( 
		customer_id int auto_increment primary key,
    customer_name varchar(100),
    region varchar(50),
    city varchar(50)
);
load data infile "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\customers.csv"
into table customers 
fields terminated by ',' 
ignore 1 lines;

create table products(
	product_id int auto_increment primary key,
    product_name varchar(100),
    category varchar(50),
    sub_category varchar(50),
    unit_price decimal(10,2)
    );
load data infile "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\products.csv"
into table products 
fields terminated by ',' 
ignore 1 lines;

create table orders(
	order_id int primary key,
    order_date date,
    customer_id int,
    product_id int,
    quantity int,
    discount decimal(5,2),
    sales decimal(10,2),
    profit decimal(10,2),
    payment_mode varchar(50),
    foreign key(customer_id) references customers(customer_id),
    foreign key(product_id)references products(product_id)
);
load data infile "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\orders.csv"
into table orders
fields terminated by ',' 
ignore 1 lines;

select * from customers;
select * from products;
select * from orders;


##计算整体情况
select count(distinct order_id) as 总订单量,
	sum(quantity) as 总销量,
    round(sum(sales),2) as 总销售额,
    round(sum(profit),2) as 总利润,
    round(sum(profit)/sum(sales)*100,2) as 利润率,
    round(sum(sales)/count(distinct order_id)*100,2) as 客单价
from orders;


##月度销售趋势及环比增长率
with monthly_sale as(
select date_format(order_date,'%Y-%m') as 月份,
	round(sum(sales),2) as 本月销售额,
    round(sum(profit),2) as 本月利润
from orders
group by date_format(order_date,'%Y-%m')
)
select `月份`,
	`本月销售额`,
    `本月利润`,
    lag(`本月销售额`)over(order by `月份`) as 上个月的销售额,
    round((`本月销售额`-ifnull(lag(`本月销售额`)over(order by `月份`),0))/nullif(lag(`本月销售额`)over(order by `月份`),0)*100,2) as 环比增长率
from monthly_sale
order by `月份`;


##产品销售额top10
select p.product_id,
	p.product_name,
    round(sum(o.sales),2) as 销售额
from orders o
join products p on o.product_id=p.product_id
group by p.product_id,p.product_name,p.category
order by `销售额` desc
limit 10;


##产品利润率top10
select p.product_id,
	p.product_name,
	round(sum(o.sales),2) as 销售额,
    round(sum(o.profit),2) as 利润,
    round((sum(o.profit)/sum(o.sales)),2) as 利润率
from orders o
join products p on o.product_id=p.product_id
group by p.product_id,p.product_name
order by `利润率` desc
limit 10;


##帕累托分析
with product_sale as(
	select p.product_id,
			p.product_name,
			p.category,
			sum(o.sales) as 销售额,
            sum(sum(o.sales))over(order by sum(o.sales)desc) as 累计销售额,
        sum(sum(o.sales))over() as 总销售额,
        round(sum(sum(o.sales))over(order by sum(o.sales)desc)/sum(sum(o.sales))over(),2) as 累计销售额占比
	from orders o
	join products p on o.product_id=p.product_id
	group by p.product_id,p.product_name,p.category
)
SELECT *
FROM product_sale
WHERE 累计销售额占比 <= 0.8;

select max(order_date) from orders;
##RFM用户行为分析 假设最晚时间为 2025-10-03
with customers_rfm as(
select c.customer_id,
c.customer_name,
max(o.order_date) as last_date,
datediff('2025-10-03',max(o.order_date)) as R,
count(distinct o.order_id) as F,
round(sum(o.sales),2) as M
from customers c
join orders o on c.customer_id=o.customer_id
group by c.customer_id,c.customer_name),
rfm_score as(
select *,
ntile(5)over(order by R desc) as R_score,
ntile(5)over(order by F) as F_score,
ntile(5)over(order by M) as M_score
from customers_rfm),
rfm_binary as (
select *,
if (R_score >=3 ,'高' ,'低') as R_bin,
if (F_score >=3 ,'高' ,'低') as F_bin,
if (M_score >=3 ,'高' ,'低') as M_bin
from rfm_score)
select customer_id,
customer_name,
R,F,M,
R_score,F_score,M_score,
concat(R_score,F_score,M_score) as rfm_cell,
concat(R_bin,F_bin,M_bin) as rfm_bin,
case when R_bin = '高' and F_bin = '高' and M_bin = '高' then '重要价值用户'
	 when R_bin = '高' and F_bin = '低' and M_bin = '高' then '重要发展用户'
     when R_bin = '低' and F_bin = '高' and M_bin = '高' then '重要保持用户'
     when R_bin = '低' and F_bin = '低' and M_bin = '高' then '重要挽留用户'
     when R_bin = '高' and F_bin = '高' and M_bin = '低' then '一般价值用户'
     when R_bin = '高' and F_bin = '低' and M_bin = '低' then '一般发展用户'
     when R_bin = '低' and F_bin = '高' and M_bin = '低' then '一般保持用户'
     else '一般挽留用户'
     end as customer_segment
from rfm_binary;

#地区销售额及利润
select  c.region,
c.city,
round(sum(o.sales),2) as 销售额,
round(sum(o.profit),2) as 利润,
count(distinct o.order_id) as 销量
from customers c
join orders o on c.customer_id=o.customer_id
group by c.region,c.city
order by `销售额` desc;

##季度同比

with quarterly as (
select year(order_date) as year1,
quarter(order_date) as quarter1,
round(sum(sales),2) as 销售额,
round(sum(profit),2) as 利润
from orders
group by year1,quarter1
)
select year1,
quarter1,
`销售额`,
`利润`,
lag(`销售额`,4)over(order by year1,quarter1) as 上一季度,
round((`销售额`-lag(`销售额`,4)over(order by year1,quarter1))/lag(`销售额`,4)over(order by year1,quarter1)*100,2) as 季度同比
from quarterly
order by year1,quarter1 desc;