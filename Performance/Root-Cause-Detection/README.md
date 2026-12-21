SQL Server Performance Root Cause Detection
Overview
This module contains SQL Server diagnostic scripts designed to identify, investigate, and analyze the root causes of database performance issues.

Objectives
    •	Identify CPU and memory-related performance bottlenecks.
    •	Investigate high-duration and resource-intensive queries.
    •	Analyze wait statistics and wait types.
    •	Detect excessive logical and physical reads.
    •	Identify query execution plan inefficiencies.
    •	Investigate performance degradation and abnormal workload patterns.

Diagnostic Areas

Area	                Description
CPU Analysis        	Identify CPU-intensive queries and workloads.
Memory Analysis	      Investigate memory pressure and memory grants.
Wait Statistics	      Analyze SQL Server wait types and bottlenecks.
Query Analysis	      Identify expensive queries and execution patterns.
Execution Plans	      Investigate inefficient execution plans.
I/O Analysis	        Detect excessive disk read and write activity.

Requirements
    •	Microsoft SQL Server 2016 or later.
    •	SQL Server Management Studio (SSMS).
    •	Appropriate server-level monitoring permissions.

Usage
Execute the diagnostic scripts using SQL Server Management Studio.
Review the collected diagnostic information to identify potential performance bottlenecks and determine their root causes.

Important Notes
    •	Diagnostic results should be evaluated in the context of the overall workload.
    •	Some diagnostic queries may require elevated permissions.
    •	Scripts are designed for monitoring and analysis, not automatic configuration changes.

Disclaimer
These scripts are provided for educational and professional database administration purposes. 
Always test in a non-production environment before using them in production.

