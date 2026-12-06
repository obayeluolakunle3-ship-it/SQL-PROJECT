-- LocationMaster
Drop table if exists #LocationMaster
Select pb.BusinessEntityID, pb.AddressID as AddressId, pa.AddressLine1, City, pa.StateProvinceID, 
ps.Name as province, Pc.CountryRegionCode, pc.Name as Country
Into #LocationMaster
From Person.BusinessEntityAddress as pb
Left Join Person.Address as pa on pb.AddressID = pa.AddressID
Left Join Person.StateProvince as ps on pa.StateProvinceID = ps.StateProvinceID
Left Join Person.CountryRegion as pc on ps.CountryRegionCode = pc.CountryRegionCode

-- CustomerMaster

Select Sc.CustomerID, ss.name as StoreName,
CONCAT(firstname,' ', MiddleName,' ', LastName) as Customer_Name, ppp.PhoneNumber, 
Case when StoreID is null then 'Individual Customer' else 'Store Contact' end as Customer_Type, 
lm.AddressLine1, lm.City, lm.province, lm.Country
Into #CustomerMaster
From Sales.Customer as sc
left Join Sales.Store as ss on sc.StoreID = ss.BusinessEntityID
Left Join Person.Person as pp on Sc.PersonID = pp.BusinessEntityID
Left Join Person.PersonPhone as ppp on Sc.CustomerID = ppp.BusinessEntityID
Left Join #LocationMaster as lm on sc.CustomerID = lm.BusinessEntityID

-- ProductMaster

Select pp.ProductID, pp.Name as ProductName, pps.Name as SubcategoryName, ppc.Name as CategoryName,
Case when SellEndDate is null then 'Currently Sold' else 'Discontinued' end as ProductStatus
Into #ProductMaster
From Production.Product as pp
Left Join Production.ProductSubcategory as pps on pp.ProductSubcategoryID = pps.ProductSubcategoryID
left Join Production.ProductCategory as ppc on pps.ProductCategoryID = ppc.ProductCategoryID

-- ProductSalesMaster

Select ss.SalesOrderDetailID, ss.OrderQty, ss.UnitPrice,
(OrderQty* UnitPrice) as GrossSales, ss.ProductID,
pm.ProductName, CategoryName,SubcategoryName,ProductStatus
into #ProductSalesMaster
From Sales.SalesOrderDetail as ss
Left Join #ProductMaster as pm on ss.ProductID = pm.ProductID

-- Product Ranking Within Categories 

SELECT ProductID, ProductName, CategoryName, Sum(GrossSales) TotalGrossSales,
Dense_Rank() over(Partition by CategoryName Order By Sum(GrossSales) Desc) ProductRank
FROM #ProductSalesMaster
Group by ProductID, ProductName, CategoryName
Order By CategoryName, TotalGrossSales Desc

-- Customers Who Have Never Purchased 

Select CM.CustomerID,
NULLIF (TRIM(CUSTOMER_NAME), '') CustomerName, 
StoreName, CM.Customer_Type, PhoneNumber,AddressLine1,City,province,Country
From #CustomerMaster AS CM
LEFT jOIN Sales.SalesOrderHeader AS SOH ON CM.CustomerID = SOH.CustomerID 
Where SOH.CustomerID is null


-- Customer Revenue Segmentation  

with Revenue_Segmentation as( 
Select CM.CustomerID,
NULLIF (TRIM(CUSTOMER_NAME), '') CustomerName, 
StoreName, CM.Customer_Type, PhoneNumber,AddressLine1,City,province,Country, 
sum(TotalDue) as TotalRevenue
From #CustomerMaster AS CM
LEFT jOIN Sales.SalesOrderHeader AS SOH ON CM.CustomerID = SOH.CustomerID
where SOH.CustomerID is not null
Group by CM.CustomerID,
NULLIF (TRIM(CUSTOMER_NAME), ''), 
StoreName, CM.Customer_Type, PhoneNumber,AddressLine1,City,province,Country
)
Select CustomerID, CustomerName, Customer_Type,
	Case when TotalRevenue > 1000000 then 'Diamond'
		when TotalRevenue >= 500000 then 'Platinum'
		when TotalRevenue >= 250000 then 'Gold'
		when  TotalRevenue >= 100000 then 'Silver'
		else 'Bronze' End as CustomerSegement, StoreName, TotalRevenue	
From Revenue_Segmentation
Order by TotalRevenue desc


-- Monthly Sales Ranking 

Select Year(Orderdate) as OrderYear, MONTH(OrderDate) OrderMonth, Sum(TotalDue) TotalMonthlySales,
DENSE_RANK() Over(Partition by Year(Orderdate) Order by Sum(TotalDue) Desc) as MonthlySalesRank
From Sales.SalesOrderHeader
Group by Year(Orderdate), MONTH(OrderDate)
Order by OrderYear


-- Highest-Selling Month

With Ranked_Sales as(
Select Year(Orderdate) as OrderYear, MONTH(OrderDate) OrderMonth, Sum(TotalDue) TotalMonthlySales,
DENSE_RANK() Over(Partition by Year(Orderdate) Order by Sum(TotalDue) Desc) as MonthlySalesRank
From Sales.SalesOrderHeader
Group by Year(Orderdate), MONTH(OrderDate))

Select OrderYear, OrderMonth, TotalMonthlySales, MonthlySalesRank 
From Ranked_Sales
Where MonthlySalesRank = 1

/*
In 2022, September was the highest Selling month with total sales = 3183714.3222
In 2023, June was the highest selling month with total sales = 4610647.2153
In 2024, June was also the highest selling month with total sales = 5707181.0854
In 2025, Apirl was the highest selling month with total sales = 5847164.693
*/

-- Salesperson Target Performance 

With SalesPersonActualSales as(
Select sp.BusinessEntityID,
	CONCAT(FirstName,' ', MiddleName,' ', LastName) SalesPeople, Sum(sq.SalesQuota) as TotalTarget
From Sales.SalesPerson as sp
Left join Person.Person as pp on sp.BusinessEntityID = pp.BusinessEntityID
Left Join Sales.SalesPersonQuotaHistory as sq on sp.BusinessEntityID = sq.BusinessEntityID
Where QuotaDate >= '2024-01-01' and QuotaDate < '2025-01-01'
Group by sp.BusinessEntityID, 
	CONCAT(FirstName,' ', MiddleName,' ', LastName)),

salesmaster as (
select SalesPersonID, sum(totaldue) as  ActualSales
from Sales.SalesOrderHeader
Where year(OrderDate) = 2024 -->= '2024-01-01' and OrderDate < '2025-01-01'
Group by SalesPersonID)

select SalesPersonID, SalesPeople,ActualSales,TotalTarget, ((ActualSales/TotalTarget)*100)-100 as TargetAchievement,
Dense_Rank() Over (Order By (ActualSales/TotalTarget)*100 desc) as Ranks
From SalesPersonActualSales as ss
Left join salesmaster as sm on  ss.BusinessEntityID =  sm.SalesPersonID