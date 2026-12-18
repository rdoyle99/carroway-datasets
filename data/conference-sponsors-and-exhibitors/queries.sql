-- Carroway Research, note 4: who sponsors and exhibits at conferences and trade shows, and what it costs
-- Every CSV in this folder except revision-2026-09-23.csv was produced by the query that follows its "-- @csv" line.
-- Database: PostgreSQL. Read-only SELECT queries, first run on 23 September 2026 and run again on 29 September 2026.
--
-- Tables (only company-level and event-level fields are read):
--   v2_series             one row per event, a conference or trade show across its years
--   v2_editions           one row per dated edition of an event: start date, edition year, country,
--                         stated attendance (attendee_estimate), how it was found (source_platform)
--                         and the page or document it was found on (source_url)
--   v2_sponsorships       one row per company named on an edition's sponsor, exhibitor or partner list,
--                         with its role (sponsor, exhibitor, partner, media_partner, past_sponsor),
--                         booth number when the list gives one, and the page the list was read from
--   v2_organizations      one row per company; domain is its web domain when one was matched
--   v2_sponsorship_tiers  one row per sponsorship package or item an edition sells: its name (tier),
--                         the price as printed (price_raw) and that price read as a number (price_usd)
--   v2_raw_hits           one row per search result the collector read; dork is the search query
--
-- Shared rules, repeated inside each query so every query runs on its own:
--   In scope      editions whose start date falls in 2025 to 2028 (edition year when no start date).
--   Size band     stated attendance: under 500, 500 to 1,999, 2,000 to 9,999, 10,000 or more, not stated.
--   One edition per event: where an event has several editions, the one with the most rows of the kind
--                 being measured, then the latest start date.
--   Priced package (price files only):
--                 edition in the United States; price printed in US dollars ($ or USD, with no other
--                 currency marker and no GST); price of 250 or more; no per-area or per-person rate;
--                 package name not a ticket (admission, pass, ticket, member, student, early bird);
--                 7 rows copied from the database's own web pages (estimates) removed by id; and the
--                 edition not found through the two searches that named a dollar amount.

-- Revision, 29 September 2026. Every query below was run again on 29 September 2026 with the same rules. Changes:
--   coverage.csv         read date 2026-09-29. Two ways of finding editions that were added after 23 September are counted:
--                        head-list (a large event's own sponsor page, taken from a hand-checked list) with the event's own
--                        website, and mapyourshow (a show's exhibitor list export) with floor plans and exhibitor directories.
--                        A row counts editions dated after 2028 (none on 23 September).
--                        Two rows count the company records matched to a web domain between 24 and 29 September, from the
--                        database's repair log (v2_repair_log: one row per change, with the repair's name, the row changed and the time).
--   exhibitors-per-show.csv  Map Your Show exhibitor list exports (mapyourshow.com), loaded after 23 September, are counted
--                        with floor plans and exhibitor directories.
--   New files: entry-prices-near-median.csv, repeat-companies-by-role.csv, and two chart files that hold the top rows of
--   larger tables (top-companies-chart.csv, exhibitors-per-show-chart.csv).
--   top-companies.csv and top-companies-chart.csv: seven domains carry the name of one unit or a spelling variant in the
--                        database (samsung.com is stored as Samsung Ads, redhat.com as Red Hat AI, lg.com as LG Solutions,
--                        servicenow.com as Service Now, keyence.com as Keyence US, schmalz.com as SCHMALZ Inc., purdue.edu as
--                        Purdue Extension). They are printed with the parent's name, since every unit on the domain is counted.
--   price-sensitivity.csv  a fourth row repeats the method of ConferenceDB's pricing page, which shows different medians.
--   The 7 packages copied from the database's own web pages were checked again: no other package lists one of those pages
--   as its source, so the removal by id is unchanged.
--   revision-2026-09-23.csv sets the 23 September figures beside this run's. It was built from the CSV files of both runs,
--   not by a query. One row gives the exhibitor list count from the 23 September query run on 29 September data (60 shows).

-- @csv coverage.csv
with scope as (
  select e.* from v2_editions e
  where coalesce(extract(year from e.start_date), e.year) between 2025 and 2028
),
us as (
  select s.* from scope s
  where lower(trim(s.country)) in ('usa', 'united states', 'us', 'u.s.', 'u.s.a.', 'united states of america')
),
dollar_search as (
  select h.url from v2_raw_hits h where h.dork like '%"$10,000"%' or h.dork like '%"$5,000"%'
),
priced as (
  select t.* from v2_sponsorship_tiers t join us on us.id = t.edition_id
  where t.price_usd >= 250
    and t.price_raw ~* '(\$|usd)'
    and t.price_raw !~* '(sgd|(^|[^u])s\$|nzd|nz\$|hkd|hk\$|r\$|mxn|mx\$|c\$|cad|cdn|a\$|aud|€|eur|£|gbp|chf|gst)'
    and t.price_raw !~* '(sq[. ]*f|square f|nsf|sqm|sq[. ]*m([^a-z]|$)|m2|m²|per person|/ *person|per attendee|per head|/ *sf([^a-z]|$)|per sf([^a-z]|$)|/ *ft([^a-z]|$)|per foot)'
    and t.tier !~* '((^|[^a-z])(admission|pass|passes|ticket)([^a-z]|$)|^member|^non-member|^student$|^early bird$)'
    and t.id not in (814, 1414, 1857, 2162, 4367, 4496, 5339)
),
priced_kept as (
  select p.* from priced p join us on us.id = p.edition_id
  where us.source_url is null or us.source_url not in (select url from dollar_search)
),
m as (
  select 1 as k, 'all' as part, 'data read on' as measure, '2026-09-29' as value, 'read-only queries' as note
  union all select 2, 'all', 'first edition added', (select min(created_at)::date::text from v2_editions), 'the collector began on this date'
  union all select 3, 'all', 'last edition added', (select max(created_at)::date::text from v2_editions), ''
  union all select 4, 'all', 'events', (select count(distinct series_id)::text from v2_editions), 'conferences and trade shows with at least one edition'
  union all select 5, 'all', 'editions', (select count(*)::text from v2_editions), ''
  union all select 6, 'all', 'editions found through a sponsorship or exhibitor prospectus document', (select count(*)::text from v2_editions where source_platform = 'prospectus'), ''
  union all select 7, 'all', 'editions found on an event ticketing or registration platform', (select count(*)::text from v2_editions where source_platform in ('tito', 'cvent', 'luma', 'bizzabo', 'accelevents', 'splashthat', 'swapcard', 'eventcreate', 'sched', 'eventscase')), ''
  union all select 8, 'all', 'editions read on the event''s own website', (select count(*)::text from v2_editions where source_platform like 'seed%' or source_platform in ('web', 'head-list')), 'seeded from public event lists or a checked list of large vendor-run events, or a large event''s own sponsor page'
  union all select 9, 'all', 'editions loaded from a floor plan, exhibitor directory or exhibitor list export', (select count(*)::text from v2_editions where source_platform in ('expofp', 'smallworldlabs', 'mapyourshow')), ''
  union all select 10, 'all', 'editions dated 2025 to 2028', (select count(*)::text from scope), 'in scope for every analysis'
  union all select 11, 'all', 'editions dated before 2025', (select count(*)::text from v2_editions where coalesce(extract(year from start_date), year) < 2025), 'excluded'
  union all select 11.5, 'all', 'editions dated after 2028', (select count(*)::text from v2_editions where coalesce(extract(year from start_date), year) > 2028), 'excluded'
  union all select 12, 'all', 'editions with no date', (select count(*)::text from v2_editions where start_date is null and year is null), 'excluded'
  union all select 13, 'all', 'in-scope editions with a stated attendance', (select count(*)::text from scope where attendee_estimate is not null), ''
  union all select 13.5, 'all', 'in-scope editions with no stated attendance', (select count(*)::text from scope where attendee_estimate is null), ''
  union all select 14, 'lists', 'company rows on sponsor, exhibitor and partner lists', (select count(*)::text from v2_sponsorships), 'all roles, all editions'
  union all select 15, 'lists', 'companies named on those lists', (select count(distinct organization_id)::text from v2_sponsorships), ''
  union all select 15.5, 'lists', 'company records matched to a web domain by a search step, 24 to 29 September', (select count(distinct row_id)::text from v2_repair_log where repair = 'llm-domains' and at >= '2026-09-24'), 'from the database''s repair log'
  union all select 15.6, 'lists', 'company records matched to a web domain from a company database, 24 to 29 September', (select count(distinct row_id)::text from v2_repair_log where repair = 'salesco-domains' and at >= '2026-09-24'), 'from the database''s repair log'
  union all select 16, 'lists', 'in-scope editions with at least one company named as sponsor', (select count(distinct sp.edition_id)::text from v2_sponsorships sp join scope s on s.id = sp.edition_id where sp.role = 'sponsor'), ''
  union all select 17, 'prices', 'packages and items in the database', (select count(*)::text from v2_sponsorship_tiers), 'all editions'
  union all select 18, 'prices', 'packages with a price read as a number', (select count(*)::text from v2_sponsorship_tiers where price_usd is not null), ''
  union all select 19, 'prices', 'priced packages at in-scope editions in the United States', (select count(*)::text from v2_sponsorship_tiers t join us on us.id = t.edition_id where t.price_usd is not null), ''
  union all select 18.5, 'prices', 'packages copied from the database''s own web pages', (select count(*)::text from v2_sponsorship_tiers where id in (814, 1414, 1857, 2162, 4367, 4496, 5339)), 'estimates, all editions; removed by id'
  union all select 20, 'prices', 'of those, packages kept after the currency, rate, ticket and minimum rules', (select count(*)::text from priced), ''
  union all select 21, 'prices', 'editions with a kept package', (select count(distinct edition_id)::text from priced), ''
  union all select 22, 'prices', 'packages at editions found through searches that named a dollar amount', (select (count(*) - (select count(*) from priced_kept))::text from priced), 'left out; searches for "platinum sponsor" "$10,000" and "gold sponsor" "$5,000"'
  union all select 23, 'prices', 'editions found through searches that named a dollar amount', (select (count(distinct edition_id) - (select count(distinct edition_id) from priced_kept))::text from priced), 'left out'
  union all select 24, 'prices', 'packages analyzed at editions kept', (select count(*)::text from priced_kept), 'before keeping one edition per event'
  union all select 25, 'prices', 'minimum package price kept, US dollars', '250', 'lower prices were mostly per-person or per-square-foot rates and tickets'
)
select part, measure, value, note from m order by k;

-- @csv rows-by-role.csv
with r as (
  select sp.role, sp.edition_id, sp.organization_id, (o.domain is not null) as has_domain,
    case sp.role when 'sponsor' then 1 when 'exhibitor' then 2 when 'partner' then 3 when 'media_partner' then 4 else 5 end as k
  from v2_sponsorships sp join v2_organizations o on o.id = sp.organization_id
)
select role, rows, editions, companies, rows_with_web_domain, with_web_domain_pct from (
  select k, case role when 'media_partner' then 'media partner' when 'past_sponsor' then 'past sponsor' else role end as role,
    count(*) as rows, count(distinct edition_id) as editions, count(distinct organization_id) as companies,
    count(*) filter (where has_domain) as rows_with_web_domain,
    round((100.0 * count(*) filter (where has_domain) / count(*))::numeric, 1) as with_web_domain_pct
  from r group by k, role
  union all
  select 9, 'all roles', count(*), count(distinct edition_id), count(distinct organization_id),
    count(*) filter (where has_domain), round((100.0 * count(*) filter (where has_domain) / count(*))::numeric, 1)
  from r
) x order by k;

-- @csv price-ladder-by-size.csv
with us as (
  select e.* from v2_editions e
  where coalesce(extract(year from e.start_date), e.year) between 2025 and 2028
    and lower(trim(e.country)) in ('usa', 'united states', 'us', 'u.s.', 'u.s.a.', 'united states of america')
    and (e.source_url is null or e.source_url not in (
      select h.url from v2_raw_hits h where h.dork like '%"$10,000"%' or h.dork like '%"$5,000"%'))
),
priced as (
  select t.edition_id, t.price_usd from v2_sponsorship_tiers t join us on us.id = t.edition_id
  where t.price_usd >= 250
    and t.price_raw ~* '(\$|usd)'
    and t.price_raw !~* '(sgd|(^|[^u])s\$|nzd|nz\$|hkd|hk\$|r\$|mxn|mx\$|c\$|cad|cdn|a\$|aud|€|eur|£|gbp|chf|gst)'
    and t.price_raw !~* '(sq[. ]*f|square f|nsf|sqm|sq[. ]*m([^a-z]|$)|m2|m²|per person|/ *person|per attendee|per head|/ *sf([^a-z]|$)|per sf([^a-z]|$)|/ *ft([^a-z]|$)|per foot)'
    and t.tier !~* '((^|[^a-z])(admission|pass|passes|ticket)([^a-z]|$)|^member|^non-member|^student$|^early bird$)'
    and t.id not in (814, 1414, 1857, 2162, 4367, 4496, 5339)
),
per_edition as (
  select p.edition_id, us.series_id, us.start_date, us.attendee_estimate,
    min(p.price_usd) as entry_usd, max(p.price_usd) as top_usd, count(*) as packages
  from priced p join us on us.id = p.edition_id
  group by p.edition_id, us.series_id, us.start_date, us.attendee_estimate
),
events as (
  select *,
    case when attendee_estimate is null then 'Not stated' when attendee_estimate < 500 then 'Under 500'
         when attendee_estimate < 2000 then '500 to 1,999' when attendee_estimate < 10000 then '2,000 to 9,999'
         else '10,000 or more' end as size_band,
    case when attendee_estimate is null then 5 when attendee_estimate < 500 then 1
         when attendee_estimate < 2000 then 2 when attendee_estimate < 10000 then 3 else 4 end as k
  from (
    select pe.*, row_number() over (partition by series_id order by packages desc, start_date desc nulls last, edition_id desc) as rn
    from per_edition pe
  ) x where rn = 1
),
bands as (
  select k, size_band, entry_usd, top_usd, packages from events
  union all
  select 9, 'All events', entry_usd, top_usd, packages from events
)
select size_band, events, packages,
  entry_p25_usd, entry_median_usd, entry_p75_usd, top_p25_usd, top_median_usd, top_p75_usd,
  median_packages, median_top_to_entry_ratio
from (
  select k, size_band, count(*) as events, sum(packages) as packages,
    round((percentile_cont(0.25) within group (order by entry_usd::float8))::numeric) as entry_p25_usd,
    round((percentile_cont(0.5) within group (order by entry_usd::float8))::numeric) as entry_median_usd,
    round((percentile_cont(0.75) within group (order by entry_usd::float8))::numeric) as entry_p75_usd,
    round((percentile_cont(0.25) within group (order by top_usd::float8))::numeric) as top_p25_usd,
    round((percentile_cont(0.5) within group (order by top_usd::float8))::numeric) as top_median_usd,
    round((percentile_cont(0.75) within group (order by top_usd::float8))::numeric) as top_p75_usd,
    round((percentile_cont(0.5) within group (order by packages::float8))::numeric, 1) as median_packages,
    round((percentile_cont(0.5) within group (order by (top_usd::float8 / entry_usd::float8)))::numeric, 1) as median_top_to_entry_ratio
  from bands group by k, size_band
) x order by k;

-- @csv prices-by-tier-name.csv
with us as (
  select e.* from v2_editions e
  where coalesce(extract(year from e.start_date), e.year) between 2025 and 2028
    and lower(trim(e.country)) in ('usa', 'united states', 'us', 'u.s.', 'u.s.a.', 'united states of america')
    and (e.source_url is null or e.source_url not in (
      select h.url from v2_raw_hits h where h.dork like '%"$10,000"%' or h.dork like '%"$5,000"%'))
),
priced as (
  select t.edition_id, t.tier, t.price_usd from v2_sponsorship_tiers t join us on us.id = t.edition_id
  where t.price_usd >= 250
    and t.price_raw ~* '(\$|usd)'
    and t.price_raw !~* '(sgd|(^|[^u])s\$|nzd|nz\$|hkd|hk\$|r\$|mxn|mx\$|c\$|cad|cdn|a\$|aud|€|eur|£|gbp|chf|gst)'
    and t.price_raw !~* '(sq[. ]*f|square f|nsf|sqm|sq[. ]*m([^a-z]|$)|m2|m²|per person|/ *person|per attendee|per head|/ *sf([^a-z]|$)|per sf([^a-z]|$)|/ *ft([^a-z]|$)|per foot)'
    and t.tier !~* '((^|[^a-z])(admission|pass|passes|ticket)([^a-z]|$)|^member|^non-member|^student$|^early bird$)'
    and t.id not in (814, 1414, 1857, 2162, 4367, 4496, 5339)
),
kept_editions as (
  select edition_id from (
    select p.edition_id, row_number() over (partition by us.series_id order by count(*) desc, us.start_date desc nulls last, p.edition_id desc) as rn
    from priced p join us on us.id = p.edition_id
    group by p.edition_id, us.series_id, us.start_date
  ) x where rn = 1
),
named as (
  select p.edition_id, p.price_usd,
    case
      when p.tier ~* '(^|[^a-z])diamond([^a-z]|$)' and p.tier !~* '(platinum|gold|silver|bronze)' then 'Diamond'
      when p.tier ~* '(^|[^a-z])platinum([^a-z]|$)' and p.tier !~* '(diamond|gold|silver|bronze)' then 'Platinum'
      when p.tier ~* '(^|[^a-z])gold([^a-z]|$)' and p.tier !~* '(diamond|platinum|silver|bronze)' then 'Gold'
      when p.tier ~* '(^|[^a-z])silver([^a-z]|$)' and p.tier !~* '(diamond|platinum|gold|bronze)' then 'Silver'
      when p.tier ~* '(^|[^a-z])bronze([^a-z]|$)' and p.tier !~* '(diamond|platinum|gold|silver)' then 'Bronze'
      when p.tier ~* '(booth|table ?top|exhibit(or)? (space|table)|10 ?x ?10|10. ?x ?10.|^exhibit(or)?s?$|^exhibit(or)? (fee|package|registration|rate)$)'
        and p.tier !~* '(graphic|wrap|brand|foyer|lounge|passport|map|aisle|carpet|sign|cling|banner|sponsor|partner|upgrade|corner|island|premium|additional|add-on|electric|photo|diamond|platinum|gold|silver|bronze)'
        then 'Exhibit booth or table'
    end as tier_name,
    case
      when p.tier ~* '(^|[^a-z])diamond([^a-z]|$)' then 1 when p.tier ~* '(^|[^a-z])platinum([^a-z]|$)' then 2
      when p.tier ~* '(^|[^a-z])gold([^a-z]|$)' then 3 when p.tier ~* '(^|[^a-z])silver([^a-z]|$)' then 4
      when p.tier ~* '(^|[^a-z])bronze([^a-z]|$)' then 5 else 6
    end as k
  from priced p where p.edition_id in (select edition_id from kept_editions)
)
select tier_name, packages, events, p25_usd, median_usd, p75_usd, min_usd, max_usd from (
  select k, tier_name, count(*) as packages, count(distinct edition_id) as events,
    round((percentile_cont(0.25) within group (order by price_usd::float8))::numeric) as p25_usd,
    round((percentile_cont(0.5) within group (order by price_usd::float8))::numeric) as median_usd,
    round((percentile_cont(0.75) within group (order by price_usd::float8))::numeric) as p75_usd,
    round(min(price_usd)::numeric) as min_usd, round(max(price_usd)::numeric) as max_usd
  from named where tier_name is not null group by k, tier_name
) x order by k;

-- @csv price-sensitivity.csv
with us as (
  select e.*, (e.source_url in (select h.url from v2_raw_hits h where h.dork like '%"$10,000"%' or h.dork like '%"$5,000"%')) as dollar_search
  from v2_editions e
  where coalesce(extract(year from e.start_date), e.year) between 2025 and 2028
    and lower(trim(e.country)) in ('usa', 'united states', 'us', 'u.s.', 'u.s.a.', 'united states of america')
),
priced as (
  select t.edition_id, t.price_usd from v2_sponsorship_tiers t join us on us.id = t.edition_id
  where t.price_usd >= 250
    and t.price_raw ~* '(\$|usd)'
    and t.price_raw !~* '(sgd|(^|[^u])s\$|nzd|nz\$|hkd|hk\$|r\$|mxn|mx\$|c\$|cad|cdn|a\$|aud|€|eur|£|gbp|chf|gst)'
    and t.price_raw !~* '(sq[. ]*f|square f|nsf|sqm|sq[. ]*m([^a-z]|$)|m2|m²|per person|/ *person|per attendee|per head|/ *sf([^a-z]|$)|per sf([^a-z]|$)|/ *ft([^a-z]|$)|per foot)'
    and t.tier !~* '((^|[^a-z])(admission|pass|passes|ticket)([^a-z]|$)|^member|^non-member|^student$|^early bird$)'
    and t.id not in (814, 1414, 1857, 2162, 4367, 4496, 5339)
),
per_edition as (
  select p.edition_id, us.series_id, us.start_date, coalesce(us.dollar_search, false) as dollar_search,
    min(p.price_usd) as entry_usd, max(p.price_usd) as top_usd, count(*) as packages
  from priced p join us on us.id = p.edition_id
  group by p.edition_id, us.series_id, us.start_date, us.dollar_search
),
samples as (
  select 1 as k, 'Main sample: found without a dollar amount in the search' as sample, pe.* from per_edition pe where not dollar_search
  union all select 2, 'Left out: found through a search that named a dollar amount', pe.* from per_edition pe where dollar_search
  union all select 3, 'Both together', pe.* from per_edition pe
),
events as (
  select * from (
    select s.*, row_number() over (partition by k, series_id order by packages desc, start_date desc nulls last, edition_id desc) as rn
    from samples s
  ) x where rn = 1
),
-- Row 4 repeats the method ConferenceDB's pricing page used until 29 September 2026, 15:34 ET (function
-- cdb_price_benchmark with no industry filter): every package price above zero as stored, from any country or year,
-- including the 7 estimate rows; one row per event, its latest priced edition. Stored prices convert euros, pounds and
-- francs at fixed rates and hold other prices written with a dollar sign (C$, A$ and the like) as US dollars.
site_per_edition as (
  select e.series_id, t.edition_id, coalesce(e.start_date, make_date(coalesce(e.year, 1900), 6, 30)) as d,
    min(t.price_usd) as entry_usd, max(t.price_usd) as top_usd
  from v2_sponsorship_tiers t join v2_editions e on e.id = t.edition_id join v2_series s on s.id = e.series_id
  where t.price_usd is not null and t.price_usd > 0
  group by e.series_id, t.edition_id, d
),
site_events as (
  select distinct on (series_id) * from site_per_edition order by series_id, d desc
)
select sample, events, entry_median_usd, top_median_usd from (
  select k, sample, count(*) as events,
    round((percentile_cont(0.5) within group (order by entry_usd::float8))::numeric) as entry_median_usd,
    round((percentile_cont(0.5) within group (order by top_usd::float8))::numeric) as top_median_usd
  from events group by k, sample
  union all
  select 4, 'ConferenceDB pricing page until 29 September 2026, 15:34 ET: every stored price above zero as stored, any country or year, latest priced edition per event', count(*),
    round((percentile_cont(0.5) within group (order by entry_usd::float8))::numeric),
    round((percentile_cont(0.5) within group (order by top_usd::float8))::numeric)
  from site_events
) x order by k;

-- @csv price-sensitivity.csv, row 5
-- The rules ConferenceDB's pricing page used from 29 September 2026, 15:34 ET to 16:15 ET: a package is at least $250,
-- not a ticket, pass or per-person or per-area rate, and not copied from one of its own pages; it counts when the price
-- text is marked USD or US$, or written with a plain $ at an event in the United States, Puerto Rico or Panama, and not
-- when it carries another currency marker; each event counts once, at its latest edition with such a package.
with rows as (
  select t.id, t.edition_id, t.tier, t.price_usd, t.price_raw, t.source_url,
         e.series_id, e.year, e.start_date, e.country, e.source_url as ed_source_url,
         coalesce(e.start_date::text, coalesce(e.year, 1900)::text || '-06-30') as d
  from v2_sponsorship_tiers t
  join v2_editions e on e.id = t.edition_id
  join v2_series s on s.id = e.series_id
  where t.price_usd > 0
),
pkg as (   -- isPackage()
  select * from rows
  where price_usd >= 250
    and coalesce(tier, '') !~* '((^|[^a-z])(admission|pass|passes|ticket)([^a-z]|$)|^member|^non-member|^student$|^early bird$)'
    and coalesce(price_raw, '') !~* '(sq[. ]*f|square f|nsf|sqm|sq[. ]*m([^a-z]|$)|m2|m²|per person|/ *person|per attendee|per head|/ *sf([^a-z]|$)|per sf([^a-z]|$)|/ *ft([^a-z]|$)|per foot)'
    and coalesce(source_url, '') !~* 'conferencedatabase\.com'
),
usd as (   -- packageUSD(): not foreign, and marked USD/US$ or a plain $ at a US (PR, Panama) event
  select *,
    lower(trim(coalesce(country, ''))) in ('usa', 'united states', 'us', 'u.s.', 'u.s.a.', 'united states of america') as us_note,
    coalesce(extract(year from start_date)::int, year) between 2025 and 2028 as in_years,
    ed_source_url in (select h.url from v2_raw_hits h where h.dork like '%"$10,000"%' or h.dork like '%"$5,000"%') as dollar_search
  from pkg
  where coalesce(price_raw, '') !~* '((^|[^a-z])(sgd|nzd|hkd|mxn|cad|cdn|aud|eur|euros?|gbp|chf|gst|inr|jpy|zar|aed|sek|nok|dkk|pln|brl)([^a-z]|$)|(^|[^u])s\$|nz\$|hk\$|r\$|mx\$|c\$|a\$|€|£|₹|¥)'
    and (coalesce(price_raw, '') ~* '(usd|us ?\$)'
         or (trim(coalesce(country, '')) ~* '^(usa|us|u\.s\.|u\.s\.a\.|united states( of america)?|dc|california|tx|puerto rico|panama)$' and coalesce(price_raw, '') like '%$%'))
),
variants as (
  select 5 as k, 'ConferenceDB pricing page from 29 September 2026, 15:34 ET to 16:15 ET: packages priced in US dollars read from the price text and the event country, any country or year, latest priced edition per event' as variant, u.* from usd u
),
ed as (
  select k, variant, edition_id, series_id, max(d) as d, min(price_usd) as entry, max(price_usd) as top, count(*) as n
  from variants group by k, variant, edition_id, series_id
),
latest as (
  select distinct on (k, series_id) * from ed order by k, series_id, d desc, edition_id desc
)
select variant as sample, count(*) as events,
  round((percentile_cont(0.5) within group (order by entry::float8))::numeric) as entry_median_usd,
  round((percentile_cont(0.5) within group (order by top::float8))::numeric) as top_median_usd
from latest group by k, variant order by k;

-- @csv price-sensitivity.csv, rows 6 to 11
-- The rules ConferenceDB's pricing page uses since 29 September 2026, 16:15 ET (its libs/price-clean.js and
-- libs/price-bench.js): each price row carries its published currency (currency, price_amount, usd_amount, fx_date),
-- and rows not yet labeled fall back to the price text and the event country. A package counts when it was published in
-- US dollars; the package rules and the one-edition-per-event rule are the same as for row 5. Rows 7 to 10 narrow those
-- rules step by step to this note's scope and edition rule, and row 11 counts the events left out.
with rows as (
  select t.id, t.edition_id, t.tier, t.price_usd, t.price_raw, t.source_url, t.currency, t.price_amount, t.usd_amount,
         e.series_id, e.year, e.start_date, e.country, e.source_url as ed_source_url,
         coalesce(e.start_date::text, coalesce(e.year, 1900)::text || '-06-30') as d
  from v2_sponsorship_tiers t
  join v2_editions e on e.id = t.edition_id
  join v2_series s on s.id = e.series_id
  where t.price_usd > 0
),
pub as (   -- published(): the stored currency when labeled, else inferred from the printed string and the country
  select r.*,
    case
      when currency is not null and currency <> 'none' then case when price_amount > 0 then currency end
      when currency = 'none' then null
      when coalesce(price_raw, '') ~* '((^|[^a-z])(sgd|nzd|hkd|mxn|cad|cdn|aud|eur|euros?|gbp|chf|gst|inr|jpy|zar|aed|sek|nok|dkk|pln|brl)([^a-z]|$)|(^|[^u])s\$|nz\$|hk\$|r\$|mx\$|c\$|a\$|€|£|₹|¥)' then 'unknown'
      when coalesce(price_raw, '') ~* '(usd|us ?\$)'
        or (trim(coalesce(country, '')) ~* '^(usa|us|u\.s\.|u\.s\.a\.|united states( of america)?|dc|california|tx|puerto rico|panama)$' and coalesce(price_raw, '') like '%$%') then 'USD'
      else 'unknown'
    end as pub_currency,
    case when currency is not null and currency <> 'none' then price_amount else price_usd end as pub_amount,
    case
      when currency is not null and currency <> 'none' then usd_amount
      when currency is null and coalesce(price_raw, '') !~* '((^|[^a-z])(sgd|nzd|hkd|mxn|cad|cdn|aud|eur|euros?|gbp|chf|gst|inr|jpy|zar|aed|sek|nok|dkk|pln|brl)([^a-z]|$)|(^|[^u])s\$|nz\$|hk\$|r\$|mx\$|c\$|a\$|€|£|₹|¥)'
        and (coalesce(price_raw, '') ~* '(usd|us ?\$)'
          or (trim(coalesce(country, '')) ~* '^(usa|us|u\.s\.|u\.s\.a\.|united states( of america)?|dc|california|tx|puerto rico|panama)$' and coalesce(price_raw, '') like '%$%')) then price_usd
    end as pub_usd
  from rows r
),
pkg as (   -- isPackage()
  select * from pub
  where pub_currency is not null
    and coalesce(pub_usd, pub_amount) >= 250
    and coalesce(tier, '') !~* '((^|[^a-z])(admission|pass|passes|ticket)([^a-z]|$)|^member|^non-member|^student$|^early bird$)'
    and coalesce(price_raw, '') !~* '(sq[. ]*f|square f|nsf|sqm|sq[. ]*m([^a-z]|$)|m2|m²|per person|/ *person|per attendee|per head|/ *sf([^a-z]|$)|per sf([^a-z]|$)|/ *ft([^a-z]|$)|per foot)'
    and coalesce(source_url, '') !~* 'conferencedatabase\.com'
),
usd as (   -- packageUSD(): published in US dollars
  select *,
    lower(trim(coalesce(country, ''))) in ('usa', 'united states', 'us', 'u.s.', 'u.s.a.', 'united states of america') as us_note,
    coalesce(extract(year from start_date)::int, year) between 2025 and 2028 as in_years,
    ed_source_url in (select h.url from v2_raw_hits h where h.dork like '%"$10,000"%' or h.dork like '%"$5,000"%') as dollar_search
  from pkg where pub_currency = 'USD' and pub_usd is not null
),
variants as (
  select 6 as k, 'ConferenceDB pricing page from 29 September 2026, 16:15 ET: packages published in US dollars by the stored currency label, any country or year, latest priced edition per event' as variant, u.* from usd u
  union all select 7, 'Same rules, events in the United States only', u.* from usd u where us_note
  union all select 8, 'Same rules, events in the United States dated 2025 to 2028', u.* from usd u where us_note and in_years
  union all select 9, 'Same rules, events in the United States dated 2025 to 2028, without the events found through dollar-amount searches', u.* from usd u where us_note and in_years and not dollar_search
  union all select 10, 'Same as the row above, taking each event''s edition with the most priced packages instead of its latest', u.* from usd u where us_note and in_years and not dollar_search
),
ed as (
  select k, variant, edition_id, series_id, max(d) as d, min(pub_usd) as entry, max(pub_usd) as top, count(*) as n
  from variants group by k, variant, edition_id, series_id
),
latest as (
  select distinct on (k, series_id) * from ed
  order by k, series_id, case when k = 10 then n else 0 end desc, d desc, edition_id desc
)
select sample, events, entry_median_usd, top_median_usd from (
  select k, variant as sample, count(*) as events,
    round((percentile_cont(0.5) within group (order by entry::float8))::numeric) as entry_median_usd,
    round((percentile_cont(0.5) within group (order by top::float8))::numeric) as top_median_usd
  from latest group by k, variant
  union all
  select 11, 'Events whose packages are all in other currencies or carry a plain $ at an event outside the US, left out of ConferenceDB''s figures since 16:15 ET',
    count(distinct series_id), null, null
  from pkg where series_id not in (select series_id from usd)
) x order by k;

-- @csv sponsors-per-event.csv
with scope as (
  select e.* from v2_editions e where coalesce(extract(year from e.start_date), e.year) between 2025 and 2028
),
per_edition as (
  select sp.edition_id, s.series_id, s.start_date, s.attendee_estimate, count(*) as sponsors
  from v2_sponsorships sp join scope s on s.id = sp.edition_id
  where sp.role = 'sponsor'
  group by sp.edition_id, s.series_id, s.start_date, s.attendee_estimate
),
events as (
  select *,
    case when attendee_estimate is null then 'Not stated' when attendee_estimate < 500 then 'Under 500'
         when attendee_estimate < 2000 then '500 to 1,999' when attendee_estimate < 10000 then '2,000 to 9,999'
         else '10,000 or more' end as size_band,
    case when attendee_estimate is null then 5 when attendee_estimate < 500 then 1
         when attendee_estimate < 2000 then 2 when attendee_estimate < 10000 then 3 else 4 end as k
  from (
    select pe.*, row_number() over (partition by series_id order by sponsors desc, start_date desc nulls last, edition_id desc) as rn
    from per_edition pe
  ) x where rn = 1
),
bands as (
  select k, size_band, sponsors from events
  union all select 9, 'All events', sponsors from events
)
select size_band, events, sponsors_named, p25_sponsors, median_sponsors, p75_sponsors, p90_sponsors,
  events_with_2_or_fewer, events_with_2_or_fewer_pct, events_with_30_or_more, events_with_30_or_more_pct
from (
  select k, size_band, count(*) as events, sum(sponsors) as sponsors_named,
    round((percentile_cont(0.25) within group (order by sponsors::float8))::numeric, 1) as p25_sponsors,
    round((percentile_cont(0.5) within group (order by sponsors::float8))::numeric, 1) as median_sponsors,
    round((percentile_cont(0.75) within group (order by sponsors::float8))::numeric, 1) as p75_sponsors,
    round((percentile_cont(0.9) within group (order by sponsors::float8))::numeric, 1) as p90_sponsors,
    count(*) filter (where sponsors <= 2) as events_with_2_or_fewer,
    round((100.0 * count(*) filter (where sponsors <= 2) / count(*))::numeric, 1) as events_with_2_or_fewer_pct,
    count(*) filter (where sponsors >= 30) as events_with_30_or_more,
    round((100.0 * count(*) filter (where sponsors >= 30) / count(*))::numeric, 1) as events_with_30_or_more_pct
  from bands group by k, size_band
) x order by k;

-- @csv repeat-companies.csv
with scope as (
  select e.* from v2_editions e where coalesce(extract(year from e.start_date), e.year) between 2025 and 2028
),
listings as (
  select sp.organization_id, s.series_id
  from v2_sponsorships sp
  join scope s on s.id = sp.edition_id
  join v2_organizations o on o.id = sp.organization_id
  where sp.role in ('sponsor', 'exhibitor', 'partner', 'media_partner') and o.domain is not null
),
per_company as (
  select organization_id, count(distinct series_id) as events, count(*) as listings
  from listings group by organization_id
),
bucketed as (
  select *,
    case when events = 1 then '1' when events = 2 then '2' when events <= 4 then '3 to 4'
         when events <= 9 then '5 to 9' else '10 or more' end as events_named_at,
    case when events = 1 then 1 when events = 2 then 2 when events <= 4 then 3 when events <= 9 then 4 else 5 end as k
  from per_company
  union all
  select *, '2 or more', 6 from per_company where events >= 2
  union all
  select *, 'All companies', 7 from per_company
)
select events_named_at, companies, companies_pct, listings, listings_pct from (
  select k, events_named_at, count(*) as companies,
    round((100.0 * count(*) / (select count(*) from per_company))::numeric, 1) as companies_pct,
    sum(listings) as listings,
    round((100.0 * sum(listings) / (select sum(listings) from per_company))::numeric, 1) as listings_pct
  from bucketed group by k, events_named_at
) x order by k;

-- @csv top-companies.csv
with scope as (
  select e.* from v2_editions e where coalesce(extract(year from e.start_date), e.year) between 2025 and 2028
),
listings as (
  select o.id as organization_id, o.name, o.domain, s.series_id, sp.role
  from v2_sponsorships sp
  join scope s on s.id = sp.edition_id
  join v2_organizations o on o.id = sp.organization_id
  where sp.role in ('sponsor', 'exhibitor', 'partner', 'media_partner') and o.domain is not null
)
select case domain when 'samsung.com' then 'Samsung' when 'redhat.com' then 'Red Hat' when 'lg.com' then 'LG'
         when 'servicenow.com' then 'ServiceNow' when 'keyence.com' then 'Keyence' when 'schmalz.com' then 'Schmalz'
         when 'purdue.edu' then 'Purdue University' else min(name) end as company,
  domain, count(distinct series_id) as events,
  count(distinct series_id) filter (where role = 'sponsor') as events_as_sponsor,
  count(distinct series_id) filter (where role = 'exhibitor') as events_as_exhibitor,
  count(distinct series_id) filter (where role in ('partner', 'media_partner')) as events_as_partner
from listings
group by domain
having count(distinct series_id) >= 10
order by events desc, domain;

-- @csv exhibitors-per-show.csv
with lists as (
  select sp.edition_id, count(*) as exhibitors, count(sp.booth) as with_booth_number,
    max(case when sp.source_url ~* 'expofp[.]com' then 'Floor plan' else 'Exhibitor directory' end) as list_source
  from v2_sponsorships sp
  where sp.role = 'exhibitor'
    and sp.source_url ~* '(expofp[.]com|/public/exhibitors[.]aspx|smallworldlabs[.]com|mapyourshow[.]com)'
  group by sp.edition_id
),
ranked as (
  -- the KBIS 2026 floor plan also lists the International Builders' Show held in the same halls that week,
  -- so that row is labeled with both shows
  select trim(case when s.name = 'Kitchen & Bath Industry Show (KBIS)' then 'KBIS and International Builders'' Show'
                   else s.name end || ' ' || coalesce(e.year::text, '')) as trade_show,
    e.start_date, l.exhibitors, l.with_booth_number, l.list_source,
    row_number() over (partition by e.series_id order by l.exhibitors desc, e.start_date desc nulls last) as rn
  from lists l join v2_editions e on e.id = l.edition_id join v2_series s on s.id = e.series_id
)
select trade_show, start_date, exhibitors, with_booth_number, list_source
from ranked where rn = 1
order by exhibitors desc;

-- @csv entry-prices-near-median.csv
-- Each entry price from $1,500 to $3,500 in the main price sample, with the number of events whose cheapest package
-- costs exactly that, and the running count of events at or below it (the median is the 285th of 569 events).
with us as (
  select e.* from v2_editions e
  where coalesce(extract(year from e.start_date), e.year) between 2025 and 2028
    and lower(trim(e.country)) in ('usa', 'united states', 'us', 'u.s.', 'u.s.a.', 'united states of america')
    and (e.source_url is null or e.source_url not in (
      select h.url from v2_raw_hits h where h.dork like '%"$10,000"%' or h.dork like '%"$5,000"%'))
),
priced as (
  select t.edition_id, t.price_usd from v2_sponsorship_tiers t join us on us.id = t.edition_id
  where t.price_usd >= 250
    and t.price_raw ~* '(\$|usd)'
    and t.price_raw !~* '(sgd|(^|[^u])s\$|nzd|nz\$|hkd|hk\$|r\$|mxn|mx\$|c\$|cad|cdn|a\$|aud|€|eur|£|gbp|chf|gst)'
    and t.price_raw !~* '(sq[. ]*f|square f|nsf|sqm|sq[. ]*m([^a-z]|$)|m2|m²|per person|/ *person|per attendee|per head|/ *sf([^a-z]|$)|per sf([^a-z]|$)|/ *ft([^a-z]|$)|per foot)'
    and t.tier !~* '((^|[^a-z])(admission|pass|passes|ticket)([^a-z]|$)|^member|^non-member|^student$|^early bird$)'
    and t.id not in (814, 1414, 1857, 2162, 4367, 4496, 5339)
),
per_edition as (
  select p.edition_id, us.series_id, us.start_date, us.attendee_estimate,
    min(p.price_usd) as entry_usd, max(p.price_usd) as top_usd, count(*) as packages
  from priced p join us on us.id = p.edition_id
  group by p.edition_id, us.series_id, us.start_date, us.attendee_estimate
),
events as (
  select * from (
    select pe.*, row_number() over (partition by series_id order by packages desc, start_date desc nulls last, edition_id desc) as rn
    from per_edition pe
  ) x where rn = 1
),
counts as (
  select entry_usd, count(*) as events from events group by entry_usd
),
cum as (
  select entry_usd, events, sum(events) over (order by entry_usd) as events_at_or_below, (select count(*) from events) as all_events
  from counts
)
select round(entry_usd::numeric) as entry_usd, events, events_at_or_below, all_events
from cum where entry_usd between 1500 and 3500 order by entry_usd;

-- @csv repeat-companies-by-role.csv
-- Companies matched to a web domain, counted within one role at a time: the share named in that role at two or more events.
with scope as (
  select e.* from v2_editions e where coalesce(extract(year from e.start_date), e.year) between 2025 and 2028
),
listings as (
  select sp.organization_id, s.series_id, case when sp.role = 'media_partner' then 'partner' else sp.role end as role
  from v2_sponsorships sp
  join scope s on s.id = sp.edition_id
  join v2_organizations o on o.id = sp.organization_id
  where sp.role in ('sponsor', 'exhibitor', 'partner', 'media_partner') and o.domain is not null
),
per_company as (
  select role, organization_id, count(distinct series_id) as events from listings group by role, organization_id
)
select listed_as, companies, at_2_or_more_events, at_2_or_more_events_pct from (
  select case role when 'sponsor' then 1 when 'exhibitor' then 2 else 3 end as k,
    case role when 'sponsor' then 'Named as a sponsor' when 'exhibitor' then 'Named as an exhibitor'
         else 'Named as a partner or media partner' end as listed_as,
    count(*) as companies,
    count(*) filter (where events >= 2) as at_2_or_more_events,
    round((100.0 * count(*) filter (where events >= 2) / count(*))::numeric, 1) as at_2_or_more_events_pct
  from per_company group by role
) x order by k;

-- @csv top-companies-chart.csv
-- Exhibit 2: the rows of top-companies.csv named at 20 or more events.
with scope as (
  select e.* from v2_editions e where coalesce(extract(year from e.start_date), e.year) between 2025 and 2028
),
listings as (
  select o.id as organization_id, o.name, o.domain, s.series_id, sp.role
  from v2_sponsorships sp
  join scope s on s.id = sp.edition_id
  join v2_organizations o on o.id = sp.organization_id
  where sp.role in ('sponsor', 'exhibitor', 'partner', 'media_partner') and o.domain is not null
)
select case domain when 'samsung.com' then 'Samsung' when 'redhat.com' then 'Red Hat' when 'lg.com' then 'LG'
         when 'servicenow.com' then 'ServiceNow' when 'keyence.com' then 'Keyence' when 'schmalz.com' then 'Schmalz'
         when 'purdue.edu' then 'Purdue University' else min(name) end as company,
  domain, count(distinct series_id) as events,
  count(distinct series_id) filter (where role = 'sponsor') as events_as_sponsor,
  count(distinct series_id) filter (where role = 'exhibitor') as events_as_exhibitor,
  count(distinct series_id) filter (where role in ('partner', 'media_partner')) as events_as_partner
from listings
group by domain
having count(distinct series_id) >= 20
order by events desc, domain;

-- @csv exhibitors-per-show-chart.csv
-- Exhibit 3: the 15 largest lists in exhibitors-per-show.csv.
with lists as (
  select sp.edition_id, count(*) as exhibitors, count(sp.booth) as with_booth_number,
    max(case when sp.source_url ~* 'expofp[.]com' then 'Floor plan' else 'Exhibitor directory' end) as list_source
  from v2_sponsorships sp
  where sp.role = 'exhibitor'
    and sp.source_url ~* '(expofp[.]com|/public/exhibitors[.]aspx|smallworldlabs[.]com|mapyourshow[.]com)'
  group by sp.edition_id
),
ranked as (
  -- the KBIS 2026 floor plan also lists the International Builders' Show held in the same halls that week,
  -- so that row is labeled with both shows
  select trim(case when s.name = 'Kitchen & Bath Industry Show (KBIS)' then 'KBIS and International Builders'' Show'
                   else s.name end || ' ' || coalesce(e.year::text, '')) as trade_show,
    e.start_date, l.exhibitors, l.with_booth_number, l.list_source,
    row_number() over (partition by e.series_id order by l.exhibitors desc, e.start_date desc nulls last) as rn
  from lists l join v2_editions e on e.id = l.edition_id join v2_series s on s.id = e.series_id
)
select trade_show, start_date, exhibitors, with_booth_number, list_source
from ranked where rn = 1
order by exhibitors desc
limit 15;
