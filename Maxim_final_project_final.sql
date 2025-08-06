

---------------------------------------
--  УДАЛЕНИЕ ДАННЫХ ПЕРЕД ЗАГРУЗКОЙ  --
---------------------------------------


truncate table detm.MAXM_promo_effectiveness_analysis restart identity;
truncate table detm.MAXM_promo_load_table_all;
truncate table detm.MAXM_promo_load_table_first;
truncate table detm.MAXM_promo_load_table_second;
truncate table detm.MAXM_promo_load_table_third;
truncate table detm.MAXM_promo_load_table_fourth;
truncate table detm.MAXM_promo_load_table_fifth;
truncate table detm.MAXM_promo_load_table_sixth;


---------------------------------
--  СОЗДАНИЕ ОСНОВНОЙ ТАБЛИЦЫ  --
---------------------------------


create table if not exists detm.MAXM_promo_effectiveness_analysis(
	analysis_id SERIAL primary key ,
	promo_id int,
	promo_name varchar,
	discount_percent decimal(15 , 3),
	start_date date,
	end_date date,
	promo_duration_days int,
	total_sales_quantity int,
	total_revenue decimal(15 , 3),
	avg_daily_sales int,
	avg_daily_revenue int,
	unique_customers_count int,
	unique_products_count int,
	unique_stores_count int,
	conversion_rate decimal(15 , 3),
	effectiveness_ratio decimal(15 , 3),
	revenue_per_day decimal(15 , 3),
	category_id int,
	category_name varchar,
	department_id int,
	department_name varchar,
	region varchar,
	loyalty_level int,
	group_sales_quantity int,
	group_revenue decimal(15 , 3),
	group_sales_ratio decimal(15 , 3),
	calculation_date date default now()::date,
	etl_version varchar default 'ver.1.0'
);


-------------------------------------------------------------------------
--  СОЗДАНИЕ ДОПОЛНИТЕЛЬНЫХ ТАБЛИЦ ДЛЯ ТРАНПОРТИРОВКИ ДАННЫХ ТАБЛИЦЫ   --
-------------------------------------------------------------------------


----------------------------------
--  СОДЕРЖАЩАЯ ОСНОВНЫЕ ДАННЫЕ  --
----------------------------------


create table if not exists detm.MAXM_promo_load_table_all
(
	promo_id int,
	promo_name varchar,
	discount_percent decimal(15 , 3),
	start_date date,
	end_date date,
	promo_duration_days int,
	category_id int,
	category_name varchar,
	department_id int,
	department_name varchar,
	region varchar,
	loyalty_level int,
	date date
);


-------------------------------------
--  ПЕРВАЯ ДОПОЛНИТЕЛЬНАЯ ТАБЛИЦА  --
-------------------------------------


create table if not exists detm.MAXM_promo_load_table_first
(
	promo_name varchar,
	total_sales_quantity int,
	total_revenue decimal(15 , 3),
	effectiveness_ratio decimal(15 , 3)
);


-------------------------------------
--  ВТОРАЯ ДОПОЛНИТЕЛЬНАЯ ТАБЛИЦА  --
-------------------------------------


create table if not exists detm.MAXM_promo_load_table_second
(
	date date,
	avg_daily_sales decimal(15 , 3),
	avg_daily_revenue decimal(15 , 3)
);


-------------------------------------
--  ТРЕТЬЯ ДОПОЛНИТЕЛЬНАЯ ТАБЛИЦА  --
-------------------------------------


create table if not exists detm.MAXM_promo_load_table_third
(
	promo_name varchar,
	unique_customers_count int,
	unique_products_count int,
	unique_stores_count int
);


----------------------------------------
--  ЧЕТВЁРТАЯ ДОПОЛНИТЕЛЬНАЯ ТАБЛИЦА  --
----------------------------------------


create table if not exists detm.MAXM_promo_load_table_fourth
(
	promo_name varchar,
	conversion_rate decimal(15, 3)
);


----------------------------------------
--  ПЯТАЯ ДОПОЛНИТЕЛЬНАЯ ТАБЛИЦА  --
----------------------------------------


create table if not exists detm.MAXM_promo_load_table_fifth
(
	date date,
	revenue_per_day decimal(15, 3)
);


----------------------------------------
--  ШЕСТАЯ ДОПОЛНИТЕЛЬНАЯ ТАБЛИЦА  --
----------------------------------------


create table if not exists detm.MAXM_promo_load_table_sixth
(
	category_name varchar,
	group_sales_quantity int,
	group_revenue decimal (15,3),
	group_sales_ratio decimal (15,3)
);


--------------------------------------------------
--  ДАННЫЕ, СФОРМИРОВАННЫЕ ИЗ ВСЕХ НАШИХ ТАБЛИЦ --
--------------------------------------------------

with all_data as 
	(
		select 
			ss.sale_id,
			ss.product_id,
			ss.store_id,
			ss.customer_id,
			to_timestamp(cast(ss.date as int))::date as date,
			quantity,
			spns.promo_id,
			spts.product_name,
			spts.category_id,
			spts.price,
			spts.brand_id,
			spns.promo_name,
			discount_percent,
			start_date,
			end_date,
			category_name,
			sd.department_id,
			sd.department_name,
			store_name,
			city,
			region,
			customer_name,
			registration_date,
			loyalty_level,
			phone_number
		from sales.sales as ss 
		 
		left join sales.products as spts
		on ss.product_id = spts.product_id
		
		left join sales.promotions as spns
		on ss.promo_id = spns.promo_id
		or ss.promo_id is null
		
		left join sales.categories as sc 
		on spts.category_id = sc.category_id
		
		left join sales.departments as sd
		on sc.department_id = sd.department_id
		
		left join sales.stores as sst
		on ss.store_id = sst.store_id
		
		left join sales.customers as scus 
		on ss.customer_id = scus.customer_id 

		
		where 1 = 1 
		and spts.is_current = 1 
		and spns.is_current = 1 
		and sc.is_current = 1 
		and sd.is_current = 1 
		and sst.is_current = 1
		and scus.is_current = 1
	)
	
	
insert into detm.MAXM_promo_load_table_all
(promo_id , promo_name, discount_percent, start_date, end_date, 
promo_duration_days, category_id, category_name, department_id, 
department_name, region, loyalty_level, date ) 
	select 
		promo_id,
		promo_name,
		discount_percent,
		to_date(start_date, 'yyyy-mm-dd') as start_date,
		to_date(end_date, 'yyyy-mm-dd') as end_date,
		(to_date(end_date, 'yyyy-mm-dd') - to_date(start_date, 'yyyy-mm-dd')) as promo_duration_days,
		category_id,
		category_name,
		department_id,
		department_name,
		region,
		loyalty_level,
		date
	from all_data;


------------------------------------------------------------------------------
--  ФОРМИРОВАНИЕ total_sales_quantity, total_revenue, effectiveness_ratio	--
------------------------------------------------------------------------------

		
with first_data_sample as 
(
	select 
		spns.promo_name,
		sum(ss.quantity) as total_sales_quantity,
		sum(ss.quantity * sp.price - ((ss.quantity * price * discount_percent) / 100)) as total_revenue,
		(sum(ss.quantity * sp.price - ((ss.quantity * price * discount_percent) / 100)) /
		sum(ss.quantity * sp.price)) as effectiveness_ratio
	from sales.promotions as spns
	
	left join sales.sales as ss
	on spns.promo_id = ss.promo_id
	or ss.promo_id is null
	
	left join sales.products as sp
	on ss.product_id = sp.product_id
	
	where 1 = 1 
	and sp.is_current = 1 
	and spns.is_current = 1
	group by spns.promo_name
)


insert into detm.MAXM_promo_load_table_first (promo_name, total_sales_quantity, total_revenue, effectiveness_ratio)
select 
	promo_name,
	total_sales_quantity,
	total_revenue,
	effectiveness_ratio
from first_data_sample;


---------------------------------------------------------------------------
--  ФОРМИРОВАНИЕ avg_daily_salesб avg_daily_revenue и revenue_per_day    --
---------------------------------------------------------------------------

with second_data_sample as 
(
	select 
		to_timestamp(cast(date as int))::date as date,
		avg(ss.quantity) as avg_daily_sales,
		avg(ss.quantity * sp.price - ((ss.quantity * price * discount_percent) / 100)) as avg_daily_revenue
	from sales.promotions as spns
	
	left join sales.sales as ss
	on spns.promo_id = ss.promo_id
	or ss.promo_id is null
	
	left join sales.products as sp
	on ss.product_id = sp.product_id
	
	where 1 = 1 
	and sp.is_current = 1 
	and spns.is_current = 1
	group by date
)

insert into  detm.MAXM_promo_load_table_second 
select
	date,
	avg_daily_sales,
	avg_daily_revenue
from second_data_sample;


------------------------------------------------------------------------------------------
--  ФОРМИРОВАНИЕ unique_customers_count, unique_products_count и unique_stores_count    --
------------------------------------------------------------------------------------------

with third_data_sample as 
(
	select 
		spns.promo_name,
		ss.customer_id as unique_customer_count,
		ss.store_id as unique_stores_count,
		ss.product_id as unique_products_count
	from sales.sales as ss
	
	left join sales.customers as sc
	on ss.customer_id = sc.customer_id
	
	left join sales.stores as sst
	on ss.store_id = sst.store_id
	
	left join sales.products as spts 
	on ss.product_id = spts.product_id
	
	left join sales.promotions as spns
	on ss.promo_id = spns.promo_id 
	or ss.promo_id is null 
	
	where 1 = 1 
	and sc.is_current = 1 
	and sst.is_current = 1
	and spts.is_current = 1
	and spns.is_current = 1
)

insert into detm.MAXM_promo_load_table_third (promo_name , unique_customers_count, unique_products_count, unique_stores_count )
select  
	promo_name,
	COUNT(DISTINCT unique_customer_count) as unique_customers_count ,
	COUNT(distinct unique_products_count) as unique_products_count,
	COUNT(distinct unique_stores_count) as unique_stores_count
from third_data_sample
group by promo_name;


-------------------------------------
--  ФОРМИРОВАНИЕ conversion_rate   --
-------------------------------------

with fourth_data_sample as 
(
	select 
		spns.promo_name,
		ss.customer_id as all_customer
	from sales.sales as ss
	
	left join sales.customers as sc
	on ss.customer_id = sc.customer_id
	
	left join sales.stores as sst
	on ss.store_id = sst.store_id
	
	left join sales.products as spts 
	on ss.product_id = spts.product_id
	left join sales.promotions as spns
	on ss.promo_id = spns.promo_id 
	or ss.promo_id is null 
	
	where 1 = 1 
	and sc.is_current = 1 
	and sst.is_current = 1
	and spts.is_current = 1
	and spns.is_current = 1
)
insert into detm.MAXM_promo_load_table_fourth (promo_name , conversion_rate)
select  
	promo_name,
	(count(distinct all_customer) / count(distinct (all_customer in 
	(
		select 
		 ss.customer_id
		from sales.sales as ss
		where ss.quantity >=1
	)
	)
	) * 100 ) as conversion_rate
from fourth_data_sample
group by promo_name, all_customer;


-------------------------------------
--  ФОРМИРОВАНИЕ revenue_per_day   --
-------------------------------------


with fifth_data_sample as 
(
	select 
		to_timestamp(cast(ss.date as int))::date as date,
		sum((ss.quantity * sp.price - ((ss.quantity * price * discount_percent) / 100)) /
		(to_date(spns.end_date, 'yyyy-mm-dd') - to_date(spns.start_date, 'yyyy-mm-dd'))) as revenue_per_day
	from sales.promotions as spns
	
	left join sales.sales as ss
	on spns.promo_id = ss.promo_id
	or ss.promo_id is null
	
	left join sales.products as sp
	on ss.product_id = sp.product_id
	
	where 1 = 1 
	and sp.is_current = 1 
	and spns.is_current = 1
	group by date , spns.end_date ,spns.start_date
)

insert into detm.MAXM_promo_load_table_fifth (date , revenue_per_day)
select 
	date,
	sum(revenue_per_day) as revenue_per_day
from fifth_data_sample
group by date;


----------------------------------------------------------------------------
--  ФОРМИРОВАНИЕ group_sales_quantity, group_revenue, group_sales_ratio   --
----------------------------------------------------------------------------


with sixth_data_sample as 
(
	select 
		coalesce(scat.category_name , coalesce(strs.region , cast(sc.loyalty_level as varchar))) as group_name,
		sum(quantity) as group_sales_quantity,
		sum(ss.quantity * spts.price - ((ss.quantity * spts.price * spns.discount_percent) / 100)) as group_revenue
	from sales.products as spts
	
	left join sales.categories as scat
	on spts.category_id = scat.category_id
	
	left join sales.sales as ss
	on spts.product_id = ss.product_id
	
	left join sales.customers as sc
	on ss.customer_id = sc.customer_id
	
	left join sales.stores as strs
	on ss.store_id = strs.store_id
	
	left join sales.promotions as spns
	on ss.promo_id = spns.promo_id
	or ss.promo_id is null
	
	where 1 = 1 
	and spts.is_current = 1
	and scat.is_current = 1 
	and sc.is_current = 1
	and strs.is_current = 1 
	and spns.is_current = 1 
	group by coalesce(scat.category_name , coalesce(strs.region , cast(sc.loyalty_level as varchar)))
)

insert into detm.MAXM_promo_load_table_sixth (category_name , group_sales_quantity, group_revenue, group_sales_ratio )
select 
	group_name,
	group_sales_quantity,
	group_revenue,
	(group_revenue  / 
	(
	 select 
	  sum(ss.quantity * spts.price - ((ss.quantity * spts.price * spns.discount_percent) / 100))
	  from sales.products as spts
	  
	  left join sales.categories as scat
	  on spts.category_id = scat.category_id
	
	  left join sales.sales as ss
	  on spts.product_id = ss.product_id
	
	  left join sales.customers as sc
	  on ss.customer_id = sc.customer_id
	
	  left join sales.stores as strs
	  on ss.store_id = strs.store_id
	
	  left join sales.promotions as spns
	  on ss.promo_id = spns.promo_id
	  or ss.promo_id is null
     
      where 1 = 1 
	  and spts.is_current = 1
	  and scat.is_current = 1 
	  and sc.is_current = 1
	  and strs.is_current = 1 
	  and spns.is_current = 1 
	  ) * 100 ) as group_sales_ratio
from sixth_data_sample
group by group_name , group_sales_quantity , group_revenue;


----------------------------------------
-- ЗАГРУЗКА ДАННЫХ В ОСНОВНУЮ ТАБЛИЦУ --
----------------------------------------


insert into detm.MAXM_promo_effectiveness_analysis
(promo_id , promo_name, discount_percent, start_date, end_date, promo_duration_days, total_sales_quantity, total_revenue, avg_daily_sales,
avg_daily_revenue, unique_customers_count, unique_products_count, unique_stores_count, conversion_rate, effectiveness_ratio, revenue_per_day,
category_id, category_name, department_id, department_name, region, loyalty_level, group_sales_quantity, group_revenue,  group_sales_ratio )
select 
	a.promo_id,
	a.promo_name,
	a.discount_percent,
	a.start_date,
	a.end_date,
	a.promo_duration_days,
	f.total_sales_quantity,
	f.total_revenue,
	s.avg_daily_sales,
	s.avg_daily_revenue,
	t.unique_customers_count,
	t.unique_products_count,
	t.unique_stores_count,
	fo.conversion_rate,
	f.effectiveness_ratio,
	fi.revenue_per_day,
	a.category_id,
	a.category_name,
	a.department_id,
	a.department_name,
	a.region,
	a.loyalty_level,
	si.group_sales_quantity,
	si.group_revenue,
	si.group_sales_ratio
from detm.MAXM_promo_load_table_all as a

left join detm.MAXM_promo_load_table_first as f
on a.promo_name = f.promo_name

left join detm.MAXM_promo_load_table_second as s
on a.date = s.date

left join detm.MAXM_promo_load_table_third as t
on a.promo_name = t.promo_name

left join detm.MAXM_promo_load_table_fourth as fo
on a.promo_name = fo.promo_name

left join detm.MAXM_promo_load_table_fifth as fi
on a.date = fi.date

left join detm.MAXM_promo_load_table_sixth as si
on a.category_name = si.category_name


------------------------------
-- ПРОВЕРКА ЗАГРУЗКИ ДАННЫХ --
------------------------------


select
	*
from detm.MAXM_promo_effectiveness_analysis;

