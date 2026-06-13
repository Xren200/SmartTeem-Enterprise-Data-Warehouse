# SQL Queries for KPI Batch 4

The queries below use the tables from `SOC.PUBLIC`. The parameters
`START_DATE` and `END_DATE` are inclusive.

## 1. Average Age of Patients Diagnosed with a certain Pathology during a certain period

Each patient is counted only once. Their age is calculated on the date of their
first consultation for the specified pathology during the period.

```sql
with params as (
    select
        'Pathology1'::varchar as pathology,
        '2026-04-29'::date as start_date,
        '2026-05-10'::date as end_date
),
diagnosed_patients as (
    select
        c.PATN_ID,
        min(c.CONS_STRT_DTTM)::date as diagnosis_date
    from SOC.PUBLIC.O_CONS c
    cross join params p
    where lower(trim(c.PATH_DSC)) = lower(trim(p.pathology))
      and c.CONS_STRT_DTTM >= p.start_date
      and c.CONS_STRT_DTTM < dateadd(day, 1, p.end_date)
    group by c.PATN_ID
)
select
    round(
        avg(datediff(day, i.BIRT_DT, d.diagnosis_date) / 365.2425),
        2
    ) as AVERAGE_AGE
from diagnosed_patients d
-- DEBUG: O_CONS.PATN_ID est directement le PART_ID de O_INDV — R_PART.SRC_ID ne matche pas PATN_ID (retourne 0 lignes)
join SOC.PUBLIC.O_INDV i
  on i.PART_ID = d.PATN_ID
where i.BIRT_DT is not null;
```

## 2. Most Prescribed Medication by Quantity for a Pathology

`DENSE_RANK` is used to return multiple medications in case of a tie.

```sql
with params as (
    select
        'Pathology66'::varchar as pathology,
        '2026-04-29'::date as start_date,
        '2026-05-10'::date as end_date
),
quantities as (
    select
        m.MEDC_ID,
        m.MEDC_CD,
        m.MEDC_NAME,
        m.MEDC_CATG,
        m.MANF_BRND,
        sum(t.MEDC_QTY) as TOTAL_QUANTITY
    from SOC.PUBLIC.O_CONS c
    join SOC.PUBLIC.O_TRET t
      on t.CONS_ID = c.CONS_ID
    join SOC.PUBLIC.R_MEDC m
      on m.MEDC_ID = t.MEDC_ID
    cross join params p
    where lower(trim(c.PATH_DSC)) = lower(trim(p.pathology))
      and c.CONS_STRT_DTTM >= p.start_date
      and c.CONS_STRT_DTTM < dateadd(day, 1, p.end_date)
    group by
        m.MEDC_ID,
        m.MEDC_CD,
        m.MEDC_NAME,
        m.MEDC_CATG,
        m.MANF_BRND
)
select *
from quantities
qualify dense_rank() over (order by TOTAL_QUANTITY desc) = 1;
```
Returns 155.
## 3. Number of Rooms That Hosted Diagnosed Patients

The period is applied to the consultation date during which the pathology was
diagnosed.

```sql
with params as (
    select
        'Pathology85'::varchar as pathology,
        '2026-04-29'::date as start_date,
        '2026-05-10'::date as end_date
)
select
    count(distinct h.ROOM_NUM) as NUMBER_OF_ROOMS
from SOC.PUBLIC.O_CONS c
join SOC.PUBLIC.O_HOSP h
  on h.CONS_ID = c.CONS_ID
cross join params p
where lower(trim(c.PATH_DSC)) = lower(trim(p.pathology))
  and c.CONS_STRT_DTTM >= p.start_date
  and c.CONS_STRT_DTTM < dateadd(day, 1, p.end_date);
```
Returns 150.
## 4. Proportion of Physicians by Specialty Who Diagnosed a Pathology

In the current model, `R_PART.SRC_TYP` contains the role/specialty coming from
`FONCTION_PERSONNEL`. The denominator corresponds to staff members of each
specialty who were active during at least part of the period.

```sql
with params as (
    select
        'Pathology1'::varchar as pathology,
        '2026-04-29'::date as start_date,
        '2026-05-10'::date as end_date
),
active_physicians as (
    select distinct
        rp.SRC_ID as STFF_ID,
        rp.SRC_TYP as SPECIALTY
    from SOC.PUBLIC.R_PART rp
    join SOC.PUBLIC.O_STFF s
      on s.PART_ID = rp.PART_ID
    cross join params p
    where rp.SRC_TYP <> 'Patient'
      and s.WORK_STRT_DTTM < dateadd(day, 1, p.end_date)
      and (
          s.WORK_END_DTTM is null
          or s.WORK_END_DTTM >= p.start_date
      )
),
diagnosing_physicians as (
    select distinct
        ma.STFF_ID,
        ma.SPECIALTY
    from active_physicians ma
    join SOC.PUBLIC.O_CONS c
      on c.STFF_ID = ma.STFF_ID
    cross join params p
    where lower(trim(c.PATH_DSC)) = lower(trim(p.pathology))
      and c.CONS_STRT_DTTM >= p.start_date
      and c.CONS_STRT_DTTM < dateadd(day, 1, p.end_date)
)
select
    ma.SPECIALTY,
    count(distinct ma.STFF_ID) as NUMBER_OF_ACTIVE_PHYSICIANS,
    count(distinct md.STFF_ID) as NUMBER_WHO_DIAGNOSED,
    round(
        100.0 * count(distinct md.STFF_ID)
        / nullif(count(distinct ma.STFF_ID), 0),
        2
    ) as PROPORTION_PCT
from active_physicians ma
left join diagnosing_physicians md
  on md.STFF_ID = ma.STFF_ID
 and md.SPECIALTY = ma.SPECIALTY
group by ma.SPECIALTY
order by ma.SPECIALTY;
```

If `FONCTION_PERSONNEL` also contains non-medical roles, add a filter in
`active_physicians` to keep only physician-related values.

## 5. Proportion of Hospitalized Patients Who Stayed at Least One Night

The population consists of patients whose hospitalization started during the
period. A night is counted whenever the calendar start and end dates differ.

```sql
with params as (
    select
        '2026-04-29'::date as start_date,
        '2026-05-10'::date as end_date
),
hospitalized_patients as (
    select
        c.PATN_ID,
        max(
            case
                when h.HOSP_END_DTTM is not null
                 and datediff(
                     day,
                     h.HOSP_STRT_DTTM::date,
                     h.HOSP_END_DTTM::date
                 ) >= 1
                then 1
                else 0
            end
        ) as STAYED_ONE_NIGHT
    from SOC.PUBLIC.O_HOSP h
    join SOC.PUBLIC.O_CONS c
      on c.CONS_ID = h.CONS_ID
    cross join params p
    where h.HOSP_STRT_DTTM >= p.start_date
      and h.HOSP_STRT_DTTM < dateadd(day, 1, p.end_date)
    group by c.PATN_ID
)
select
    count(*) as NUMBER_OF_HOSPITALIZED_PATIENTS,
    count_if(STAYED_ONE_NIGHT = 1) as NUMBER_WHO_STAYED_ONE_NIGHT,
    round(
        100.0 * count_if(STAYED_ONE_NIGHT = 1)
        / nullif(count(*), 0),
        2
    ) as PROPORTION_PCT
from hospitalized_patients;
```

## 6. Number of Unoccupied Rooms During a Period

A room is considered occupied if a hospitalization overlaps any part of the
requested period. Hospitalizations without an end date are considered ongoing.

```sql
with params as (
    select
        '2026-04-29'::date as start_date,
        '2026-05-10'::date as end_date
)
select
    count(*) as NUMBER_OF_UNOCCUPIED_ROOMS
from SOC.PUBLIC.R_ROOM r
cross join params p
where r.CRTN_DT < dateadd(day, 1, p.end_date)
  and not exists (
      select 1
      from SOC.PUBLIC.O_HOSP h
      where h.ROOM_NUM = r.ROOM_NUM
        and h.HOSP_STRT_DTTM < dateadd(day, 1, p.end_date)
        and (
            h.HOSP_END_DTTM is null
            or h.HOSP_END_DTTM >= p.start_date
        )
  );
```



## dashboard 1:
show the age distribution (bar-plot) of people diagnosed with a certain pathology during a certain time




