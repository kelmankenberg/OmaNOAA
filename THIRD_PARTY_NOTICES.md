# Third-party data

## Bundled map boundaries

`MapBoundaries.js` contains projected, simplified boundary coordinates derived
from the following datasets:

| Data | Source | License |
| --- | --- | --- |
| US states and District of Columbia | [datasets/geo-admin1-us, data/admin1-us.geojson](https://github.com/datasets/geo-admin1-us/blob/main/data/admin1-us.geojson) | [Open Data Commons PDDL 1.0](https://opendatacommons.org/licenses/pddl/1-0/); original Natural Earth data is public domain. |
| Country outlines outside the United States | [Natural Earth, ne_110m_admin_0_countries.geojson](https://github.com/nvkelso/natural-earth-vector/blob/master/geojson/ne_110m_admin_0_countries.geojson) | Public domain, per [Natural Earth terms of use](https://www.naturalearthdata.com/about/terms-of-use/). |

Coordinates were converted to normalized Web Mercator with per-path bounds
for viewport culling. Paths crossing the antimeridian were split. These
outlines are approximate cartographic data, not authoritative boundaries.

Credit to Natural Earth, Lexman, and the Open Knowledge Foundation.
The plugin's MIT license does not replace the source datasets' terms.

## Runtime services

The station directory is requested from the [WeatherIndex API](https://wxindex.org/api/).
Stream URLs refer to community-operated relay services. Audio is not bundled
or redistributed in this repository. Approximate location is optionally
requested from [ipwho.is](https://ipwho.is/).
