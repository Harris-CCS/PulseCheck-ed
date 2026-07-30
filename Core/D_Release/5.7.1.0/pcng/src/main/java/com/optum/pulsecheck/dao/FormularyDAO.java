package com.optum.pulsecheck.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.HashSet;
import java.util.HashMap;
import java.util.Comparator;
import java.util.TreeMap;

import org.apache.commons.lang.StringUtils;

import com.optum.pulsecheck.model.Drug;
import com.optum.pulsecheck.model.Site;
import com.optum.pulsecheck.model.SiteCodeShare;
import com.optum.pulsecheck.model.SiteOptionValue;
import com.optum.pulsecheck.model.SiteOptions;

public class FormularyDAO extends BaseDAO {
  public static final String TYPE_NDC = "ndc";
  public static final String TYPE_SVC = "svc";
  public static final String TYPE_ALIENCODE = "aliencode";
  public static final int LIMIT = 100;

  public static final List<String> FILTER_FLAGS = Arrays.asList(
      "inpat",
      "outpat",
      "pyxis"
  );

  public static List<Drug> findDrugsByName(Site site, String name, List<String> filters, Boolean exact, Boolean erx_search) {

	    String drugDB = site.getOptions().getOption(SiteOptions.DRUG_DB_VENDOR);
	    List<Drug> drugs = new ArrayList<>();
	    ArrayList<String> drug_names = new ArrayList<>();

	    String brand_field = "brand";
	    String as_brand = "";
	    String join_sql = "";
	    String erx_search_where = "";

	    if ( exact != true ) {
	      as_brand = " AS BRAND";
	      if ( drugDB.equals(SiteOptionValue.MULTUM) ) {
	        brand_field = "ndc_denorm.brand_description";
	        join_sql = "LEFT JOIN vantagerx..ndc_denorm ON ndc_denorm.drug_id = frm.dnum ";
	      }
	      else if ( drugDB.equals(SiteOptionValue.FDB) ) {
	        brand_field = "fdb_brand_name.brand_name";
	        join_sql = "LEFT JOIN ibex..fdb_brand_name ON fdb_brand_name.PC_ROUTED_GEN_ID = frm.dnum ";

	        // Only applies to fdb_brand_name
		    if ( erx_search ) {
			      erx_search_where = " AND fdb_brand_name.erx_search = 1";
			}

	      }
	      else if ( drugDB.equals(SiteOptionValue.FDB_CA) ) {
	        brand_field = "fdb_ca_brand_name.brand_name";
	        join_sql = "LEFT JOIN ibex..fdb_ca_brand_name ON fdb_ca_brand_name.PC_ROUTED_GEN_ID = frm.dnum ";
	      }
	    }


	    String sql =
	          "SELECT " + brand_field + as_brand
	        + " FROM ibex..frm "
	        + join_sql
	        + "WHERE frm.site = ? "
	        + "AND " + brand_field + " IS NOT NULL "
	        + "AND ( (" + brand_field + " LIKE ?) "
	        		+ "OR ( ( frm.active IS NOT NULL ) AND ( frm.active LIKE ? OR frm.active LIKE ? ) ) "
	        + ")"
	        + erx_search_where
	        + makeFilterClause(filters);


	    try (Connection conn = getConnection();
	        PreparedStatement stmt = conn.prepareStatement(sql);) {
	      int i = 1;
	      stmt.setInt(i++, site.getCodeShare().getCodeShareSiteId(SiteCodeShare.CodeShares.FORMULARY));
	      stmt.setString(i++, "%"+escapeWildcards(name)+"%");
	      stmt.setString(i++, escapeWildcards(name)+"%");
	      stmt.setString(i++, "%/"+escapeWildcards(name)+"%");

	      ResultSet rs = stmt.executeQuery();
	      while (rs.next()) {
	    	  drug_names.add(rs.getString("brand"));
	      }
	    } catch (SQLException e) {
	      // TODO Auto-generated catch block
	      e.printStackTrace();
	    }

	    // Instead of using DISTINCT in query get all results but only save unique drugs
	    List<String> unique_drugs = new ArrayList<>(new HashSet<>(drug_names));

	    // unique_drug_count should be 100 or less in size ( based on constant LIMIT )
	    int unique_drug_count = (unique_drugs.size() > LIMIT) ? LIMIT : unique_drugs.size();

	    // Splice array only take first the limit ( based on constant LIMIT = 100 )
	    List<String> limit_unique_drugs = new ArrayList<>(unique_drugs.subList(0, unique_drug_count));

	    /* Instead of using CHARINDEX and ORDER BY in Query (see below)
        	"SELECT DISTINCT TOP " + LIMIT + " " + brand_field + as_brand +", (CHARINDEX(?, " + brand_field + ") - 1000) % 1000 AS ct "
            "FROM ibex..frm "
        	...
        	...
            "ORDER BY ct, " + brand_field;
	    */
	    HashMap<String, Integer> index_map = new HashMap<String, Integer>();

	    for (String drug : limit_unique_drugs) {
            // indexOf is case sensitive so uppercase both to get correct index
            // If the string is not found, make it some big number so it shows up at the end.
    		// This would happen with active ingredients, which should show up after brand
    		//	names that contain the search.
            int nameLoc = drug.toUpperCase().indexOf(name.toUpperCase());
            if (nameLoc == -1) {
            	nameLoc = 100000;
            }
	    	index_map.put(drug, nameLoc);
	    }

	    // Use TreeMap instead of HashMap to maintain order
	    TreeMap<String, Integer> sortedMap = sortMapByValue(index_map);

	    // Populate drugs object
	    for(String key : sortedMap.keySet()) {
	    	drugs.add(new Drug(key));
	    }

	    return drugs;
	  }

	public static TreeMap<String, Integer> sortMapByValue(HashMap<String, Integer> map) {
		Comparator<String> comparator = new ValueComparator(map);
		TreeMap<String, Integer> result = new TreeMap<String, Integer>(comparator);
		result.putAll(map);
		return result;
	}

  public static List<Drug> findDrugsByType(Site site, String type, String term) {
    List<Drug> drugs = new ArrayList<>();
    String sql = "SELECT DISTINCT TOP " + LIMIT + " * FROM ibex..frm WHERE site = ? AND ";
    if (type.equals(TYPE_NDC)) {
      sql += TYPE_NDC + " LIKE ? ORDER BY " + TYPE_NDC;
    } else if (type.equals(TYPE_SVC)) {
      sql += TYPE_SVC + " LIKE ? ORDER BY " + TYPE_SVC;
    } else if (type.equals(TYPE_ALIENCODE)) {
      sql += TYPE_ALIENCODE + " LIKE ? ORDER BY " + TYPE_ALIENCODE;
    }
    try (Connection conn = getConnection();
        PreparedStatement stmt = conn.prepareStatement(sql);) {
      stmt.setInt(1, site.getCodeShare().getCodeShareSiteId(SiteCodeShare.CodeShares.FORMULARY));
      stmt.setString(2, "%" + escapeWildcards(term) + "%");
      ResultSet rs = stmt.executeQuery();
      while (rs.next()) {
        drugs.add(new Drug(rs.getString("brand"),
                   rs.getString(TYPE_NDC),
                   rs.getString(TYPE_SVC),
                   rs.getString(TYPE_ALIENCODE)));
      }
      conn.close();
    } catch (SQLException e) {
      // TODO Auto-generated catch block
      e.printStackTrace();
    }
    return drugs;
  }

  private static String makeFilterClause(List<String> filters) {
    ArrayList<String> sqlFilters = new ArrayList<>();
    for (String filter : FILTER_FLAGS) {
      if (filters.contains(filter)) {
        sqlFilters.add("frm."+filter+"='Y'");
      }
    }
    return sqlFilters.isEmpty() ? "" : " AND ("+StringUtils.join(sqlFilters, " OR ")+") ";
  }

}


// Comparator that compares Strings
class ValueComparator implements Comparator<String>{

	HashMap<String, Integer> map = new HashMap<String, Integer>();

	public ValueComparator(HashMap<String, Integer> map){
		this.map.putAll(map);
	}

	@Override
	public int compare(String s1, String s2) {
		int stringLoc1 = map.get(s1);
		int stringLoc2 = map.get(s2);

		if (stringLoc1 == stringLoc2) {
			return s1.toUpperCase().compareTo(s2.toUpperCase());
		}
		else if (stringLoc1 > stringLoc2){
			return 1;
		}
		else{
			return -1;
		}
	}
}


