use Win32::ODBC; $DB = new Win32::ODBC('ibex');
push(@FLDS,'id');
push(@FLDS,'description');
push(@FLDS,'xmladdress');
push(@FLDS,'descxmladdress');
push(@FLDS,'dtype');
push(@FLDS,'ccminlos');
push(@FLDS,'datexmladdress');
$FLDS = join(',',@FLDS);
$BASE_SQL = qq[SELECT $FLDS FROM cli WHERE id='%id%'];
$INSERT_SQL = qq[INSERT INTO cli ($FLDS) VALUES (%values%)];
$UPDATE_SQL = qq[UPDATE cli SET %fields% WHERE id='%id%'];
while(<DATA>){ chomp; my @df = split /\t/, $_; $#df = scalar(@FLDS) - 1; my $sql = $BASE_SQL; $sql =~ s/%id%/$df[0]/; $DB->Sql($sql); $DB->FetchRow(); my %sqldata = $DB->DataHash(); if($sqldata{'id'}){ my $update=$UPDATE_SQL; $update =~ s/%id%/$sqldata{id}/; my $count=0; my $fields = join(', ', map{ my $tmp = $FLDS[$count] . '=' . qq['] . $_ . qq[']; $count++;$tmp;} @df); $update =~ s/\%fields\%/$fields/g; $DB->Sql($update); my($ern,$ert,$erc) = $DB->Error(); if($ern){ print 'FAIL:',$ert,$update,qq[\n];} } else { my $insert = $INSERT_SQL; my $values = join(q[', '],@df); $values = q['] . $values . q[']; $insert =~ s/%values%/$values/; $DB->Sql($insert); my($ern,$ert,$erc) = $DB->Error(); if($ern){ print 'FAIL:',$ert,$insert,qq[\n];} } }
$DB->Close();
__DATA__
_01	Allergies - short list	/ibex_medical_charts/ibex_medical_chart/known_allergies/allergy[not(inactive_timestamp)]/name[text()]                                                                                                                                                                                                                                                                                                                                                                                                               				/ibex_medical_charts/ibex_medical_chart/known_allergies/allergy[not(inactive_timestamp)]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                       
_01i	Allergies - short list (inactive)	/ibex_medical_charts/ibex_medical_chart/known_allergies/allergy[inactive_timestamp]/name[text()]                                                                                                                                                                                                                                                                                                                                                                                                               				/ibex_medical_charts/ibex_medical_chart/known_allergies/allergy[inactive_timestamp]/inactive_timestamp                                                                                                                                                                                                                                                                                                                                                                                       
_01f	Allergy Food	/ibex_medical_charts/ibex_medical_chart/known_allergies/allergy[not(inactive_timestamp) and name="Food"]/name                                                                                                                                                                                                                                                                                                                                                                                                               				/ibex_medical_charts/ibex_medical_chart/known_allergies/allergy[not(inactive_timestamp) and name="Food"]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                          
_01l	Allergy Latex	/ibex_medical_charts/ibex_medical_chart/known_allergies/allergy[not(inactive_timestamp) and name="Latex"]/name                                                                                                                                                                                                                                                                                                                                                                                                               				/ibex_medical_charts/ibex_medical_chart/known_allergies/allergy[not(inactive_timestamp) and name="Latex"]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                          
_01a	Allergies - complete info	/ibex_medical_charts/ibex_medical_chart/known_allergies/allergy[not(inactive_timestamp)]/@multum_drug_id	/ibex_medical_charts/ibex_medical_chart/known_allergies/allergy[not(inactive_timestamp)]			/ibex_medical_charts/ibex_medical_chart/known_allergies/allergy[not(inactive_timestamp)]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                       
_01ai	Allergies - complete info (inactive)	/ibex_medical_charts/ibex_medical_chart/known_allergies/allergy[inactive_timestamp]/@multum_drug_id	/ibex_medical_charts/ibex_medical_chart/known_allergies/allergy[inactive_timestamp]			/ibex_medical_charts/ibex_medical_chart/known_allergies/allergy[inactive_timestamp]/inactive_timestamp                                                                                                                                                                                                                                                                                                                                                                                       
_05	Medications - short list	/ibex_medical_charts/ibex_medical_chart/current_medications/medication[not(inactive_timestamp)]/name[text()]                                                                                                                                                                                                                                                                                                                                                                                                       				/ibex_medical_charts/ibex_medical_chart/current_medications/medication[not(inactive_timestamp)]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                      
_05i	Medications - short list (inactive)	/ibex_medical_charts/ibex_medical_chart/current_medications/medication[inactive_timestamp]/name[text()]                                                                                                                                                                                                                                                                                                                                                                                                       				/ibex_medical_charts/ibex_medical_chart/current_medications/medication[inactive_timestamp]/inactive_timestamp                                                                                                                                                                                                                                                                                                                                                                                                      
_05c	Medications - short list and comments	/ibex_medical_charts/ibex_medical_chart/current_medications/medication[not(inactive_timestamp)]/name[text()]                                                                                                                                                                                                                                                                                                                                                                                                       	/ibex_medical_charts/ibex_medical_chart/current_medications/medication[not(inactive_timestamp)]/comment[text()]                                                                                                                                                                                                                                                                                                                                                                                                       			/ibex_medical_charts/ibex_medical_chart/current_medications/medication[not(inactive_timestamp)]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                      
_05ci	Medications - short list and comments (inactive)	/ibex_medical_charts/ibex_medical_chart/current_medications/medication[inactive_timestamp]/name[text()]                                                                                                                                                                                                                                                                                                                                                                                                       	/ibex_medical_charts/ibex_medical_chart/current_medications/medication[inactive_timestamp]/comment[text()]                                                                                                                                                                                                                                                                                                                                                                                                       			/ibex_medical_charts/ibex_medical_chart/current_medications/medication[inactive_timestamp]/inactive_timestamp                                                                                                                                                                                                                                                                                                                                                                                                      
_05a	Medications - complete info	/ibex_medical_charts/ibex_medical_chart/current_medications/medication[not(inactive_timestamp)]/@multum_drug_id                                                                                                                                                                                                                                                                                                                                                                                  	/ibex_medical_charts/ibex_medical_chart/current_medications/medication[not(inactive_timestamp)]			/ibex_medical_charts/ibex_medical_chart/current_medications/medication[not(inactive_timestamp)]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                      
_05ai	Medications - complete info (inactive)	/ibex_medical_charts/ibex_medical_chart/current_medications/medication[inactive_timestamp]/@multum_drug_id                                                                                                                                                                                                                                                                                                                                                                                  	/ibex_medical_charts/ibex_medical_chart/current_medications/medication[inactive_timestamp]			/ibex_medical_charts/ibex_medical_chart/current_medications/medication[inactive_timestamp]/inactive_timestamp                                                                                                                                                                                                                                                                                                                                                                                                      
_10	Prescriptions - short list	/ibex_medical_charts/ibex_medical_chart/prescriptions/prescription[not(inactive_timestamp)]/name[text()]                                                                                                                                                                                                                                                                                                                                                                                                            				/ibex_medical_charts/ibex_medical_chart/prescriptions/prescription[not(inactive_timestamp)]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                     
_10i	Prescriptions - short list (inactive)	/ibex_medical_charts/ibex_medical_chart/prescriptions/prescription[inactive_timestamp]/name[text()]                                                                                                                                                                                                                                                                                                                                                                                                            				/ibex_medical_charts/ibex_medical_chart/prescriptions/prescription[inactive_timestamp]/inactive_timestamp                                                                                                                                                                                                                                                                                                                                                                                                     
_10a	Prescriptions - complete info	/ibex_medical_charts/ibex_medical_chart/prescriptions/prescription[not(inactive_timestamp)]/active_ingredient_id                                                                                                                                                                                                                                                                                                                                                                                                           	/ibex_medical_charts/ibex_medical_chart/prescriptions/prescription[not(inactive_timestamp)]                                                                                                                                                                                                                                                                                                                                                                                                            			/ibex_medical_charts/ibex_medical_chart/prescriptions/prescription[not(inactive_timestamp)]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                     
_10ai	Prescriptions - complete info (inactive)	/ibex_medical_charts/ibex_medical_chart/prescriptions/prescription[inactive_timestamp]/active_ingredient_id                                                                                                                                                                                                                                                                                                                                                                                                           	/ibex_medical_charts/ibex_medical_chart/prescriptions/prescription[inactive_timestamp]                                                                                                                                                                                                                                                                                                                                                                                                            			/ibex_medical_charts/ibex_medical_chart/prescriptions/prescription[inactive_timestamp]/inactive_timestamp                                                                                                                                                                                                                                                                                                                                                                                                     
_101	Timer - Time to Nurse	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="S" and sub_type="24"]                                                                                                                                                                               				
_105	Timer - Name Indicator	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="S" and sub_type="41"]                                                                                                                                                                               				
_109	Timer - Time of Call In	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="S" and sub_type="6"]                                                                                                                                                                                				
_113	Timer - Time to Doctor Extender	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="S" and sub_type="21"]                                                                                                                                                                               				
_117	Timer - Time to Step 2 Triage	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="S" and sub_type="5"]                                                                                                                                                                                				
_121	Timer - Time to Extender	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="S" and sub_type="23"]                                                                                                                                                                               				
_125	Timer - Time to Greet	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="S" and sub_type="1"]                                                                                                                                                                                				
_129	Timer - Time to Registration	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="S" and sub_type="0"]                                                                                                                                                                                				
_133	Timer -Patient Indicator	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="S" and sub_type="40"]                                                                                                                                                                               				
_137	Timer - Time to Resident	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="S" and sub_type="22"]                                                                                                                                                                               				
_141	Timer - Time to Doctor	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="S" and sub_type="20"]                                                                                                                                                                               				
_142	Timer - Seen by Attending	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="S" and sub_type="50"]                                                                                                                                                                               				
_145	Timer - Time to Disposition	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="S" and sub_type="30"]                                                                                                                                                                               				
_149	Timer - Time to Bed	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="S" and sub_type="10"]                                                                                                                                                                               				
_145t	Time of Disposition	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="S" and sub_type="30"]/complete_timestamp                                                                                                                                                                     				
_150	Additional Diagnosis (coded)	/ibex_medical_charts/ibex_medical_chart/orders/order[type="200" and code != ""]/code                                                                                                                                                                                                                                                                                                                                                               	/ibex_medical_charts/ibex_medical_chart/orders/order[type="200" and code != ""]/order_description			/ibex_medical_charts/ibex_medical_chart/orders/order[type="200" and code != ""]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                              
_150t	Additional Diagnosis (freetext)	/ibex_medical_charts/ibex_medical_chart/orders/order[type="200" and code=""]/order_description				/ibex_medical_charts/ibex_medical_chart/orders/order[type="200" and code=""]/entry_timestamp
_151	Final Diagnosis (coded)	/ibex_medical_charts/ibex_medical_chart/orders/order[type="201" and code != ""]/code	/ibex_medical_charts/ibex_medical_chart/orders/order[type="201" and code != ""]/order_description			/ibex_medical_charts/ibex_medical_chart/orders/order[type="201" and code != ""]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                              
_151t	Final Diagnosis (freetext)	/ibex_medical_charts/ibex_medical_chart/orders/order[type="201" and code=""]/order_description				/ibex_medical_charts/ibex_medical_chart/orders/order[type="201" and code=""]/entry_timestamp
_152	Call Back	/ibex_medical_charts/ibex_medical_chart/patient_info/call_back/code                                                                                                                                                                                                                                                                                                                                                                                           	/ibex_medical_charts/ibex_medical_chart/patient_info/call_back/desc                                                                                                                                                                                                                                                                                                                                                                                            			
_153	Final Diagnosis ( Diagnosis Section )	/ibex_medical_charts/ibex_medical_chart/diagnoses/diagnosis[@type="Primary"]/code	/ibex_medical_charts/ibex_medical_chart/diagnoses/diagnosis[@type="Primary"]/description			/ibex_medical_charts/ibex_medical_chart/diagnoses/diagnosis[@type="Primary"]/dx_time
_154	Additional Diagnosis ( Diagnosis Section )	/ibex_medical_charts/ibex_medical_chart/diagnoses/diagnosis[@type="Additional"]/code	/ibex_medical_charts/ibex_medical_chart/diagnoses/diagnosis[@type="Additional"]/description			/ibex_medical_charts/ibex_medical_chart/diagnoses/diagnosis[@type="Additional"]/dx_time
_22	Medication Services - short list	/ibex_medical_charts/ibex_medical_chart/medication_services/medication_service[not(inactive_timestamp)]/name[text()]                                                                                                                                                                                                                                                                                                                                                                                                 				/ibex_medical_charts/ibex_medical_chart/medication_services/medication_service[not(inactive_timestamp)]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                    
_22i	Medication Services - short list (inactive)	/ibex_medical_charts/ibex_medical_chart/medication_services/medication_service[inactive_timestamp]/name[text()]                                                                                                                                                                                                                                                                                                                                                                                                 				/ibex_medical_charts/ibex_medical_chart/medication_services/medication_service[inactive_timestamp]/inactive_timestamp                                                                                                                                                                                                                                                                                                                                                                                    
_22a	Medication Services - complete info	/ibex_medical_charts/ibex_medical_chart/medication_services/medication_service[not(inactive_timestamp)]/component/active_ingredient_id                                                                                                                                                                                                                                                                                                                                                                                         	/ibex_medical_charts/ibex_medical_chart/medication_services/medication_service[not(inactive_timestamp)]			/ibex_medical_charts/ibex_medical_chart/medication_services/medication_service[not(inactive_timestamp)]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                    
_22ai	Medication Services - complete info (inactive)	/ibex_medical_charts/ibex_medical_chart/medication_services/medication_service[inactive_timestamp]/component/active_ingredient_id                                                                                                                                                                                                                                                                                                                                                                                         	/ibex_medical_charts/ibex_medical_chart/medication_services/medication_service[inactive_timestamp]			/ibex_medical_charts/ibex_medical_chart/medication_services/medication_service[inactive_timestamp]/inactive_timestamp                                                                                                                                                                                                                                                                                                                                                                                    
_22l	Medication Services - order number	/ibex_medical_charts/ibex_medical_chart/medication_services/medication_service[not(inactive_timestamp)]/@id	/ibex_medical_charts/ibex_medical_chart/medication_services/medication_service[not(inactive_timestamp)]/med_status			
_34	Height	/ibex_medical_charts/ibex_medical_chart/patient_info/height                                                                                                                                                                                                                                                                                                                                                                                                                                                         				/ibex_medical_charts/ibex_medical_chart/@ibex
_35	Urgency	/ibex_medical_charts/ibex_medical_chart/patient_info/urgency/code                                                                                                                                                                                                                                                                                                                                                                                                      	/ibex_medical_charts/ibex_medical_chart/patient_info/urgency/desc                                                                                                                                                                                                                                                                                                                                                                                                      			
_36	Gender	/ibex_medical_charts/ibex_medical_chart/patient_info/gender                                                                                                                                                                                                                                                                                                                                                                                                                                                         				
mu3_bs	Birth Sex	/ibex_medical_charts/ibex_medical_chart/patient_info/gender                                                                                                                                                                                                                                                                                                                                                                                                                                                         				
_37	Date of Birth	/ibex_medical_charts/ibex_medical_chart/patient_info/DOB                                                                                                                                                                                                                                                                                                                                                                                                                                                            				
_38	Zip Code	/ibex_medical_charts/ibex_medical_chart/patient_info/zip                                                                                                                                                                                                                                                                                                                                                                                                                                                            				
_38a	Patient Street Address 1	/ibex_medical_charts/ibex_medical_chart/patient_info/addr1                                                                                                                                                                                                                                                                                                                                                                                                                                                           				
_38b	Patient Street Address 2	/ibex_medical_charts/ibex_medical_chart/patient_info/addr2                                                                                                                                                                                                                                                                                                                                                                                                                                                           				
_38c	Patient City	/ibex_medical_charts/ibex_medical_chart/patient_info/city                                                                                                                                                                                                                                                                                                                                                                                                                                                          				
_38d	Patient State	/ibex_medical_charts/ibex_medical_chart/patient_info/state                                                                                                                                                                                                                                                                                                                                                                                                                                                          				
_39	SSN	/ibex_medical_charts/ibex_medical_chart/patient_info/government_id                                                                                                                                                                                                                                                                                                                                                                                                                                                            				
_40	Phone Number	/ibex_medical_charts/ibex_medical_chart/patient_info/phone                                                                                                                                                                                                                                                                                                                                                                                                                                                          				
_41	Language	/ibex_medical_charts/ibex_medical_chart/patient_info/language/code                                                                                                                                                                                                                                                                                                                                                                                                   	/ibex_medical_charts/ibex_medical_chart/patient_info/language/desc                                                                                                                                                                                                                                                                                                                                                                                                  			
_42	Race	/ibex_medical_charts/ibex_medical_chart/patient_info/races/race/code                                                                                                                                                                                                                                                                                                                                                                                                           	/ibex_medical_charts/ibex_medical_chart/patient_info/races/race/desc                                                                                                                                                                                                                                                                                                                                                                                                           			
_191	Ethnicity	/ibex_medical_charts/ibex_medical_chart/patient_info/ethnicities/ethnicity/code                                                                                                                                                                                                                                           	/ibex_medical_charts/ibex_medical_chart/patient_info/ethnicities/ethnicity/desc                                                                                                                                                                                                                                                                                                                                                                                    			
mu3_so	Sexual Orientation	/ibex_medical_charts/ibex_medical_chart/patient_info/sexual_orientations/sexual_orientation/code                                                                                                                                                                                                                                           	/ibex_medical_charts/ibex_medical_chart/patient_info/sexual_orientations/sexual_orientation/desc                                                                                                                                                                                                                                                                                                                                                                                    			
mu3_gi	Gender Identity	/ibex_medical_charts/ibex_medical_chart/patient_info/gender_identities/gender_identity/code                                                                                                                                                                                                                                           	/ibex_medical_charts/ibex_medical_chart/patient_info/gender_identities/gender_identity/desc                                                                                                                                                                                                                                                                                                                                                                                    			
_43	Complaint	/ibex_medical_charts/ibex_medical_chart/patient_info/complaint                                                                                                                                                                                                                                                                                                                                                                                                                                                      				
_44	Person ID	/ibex_medical_charts/ibex_medical_chart/patient_info/person_id                                                                                                                                                                                                                                                                                                                                                                                                                                                      				
_45	Weight	/ibex_medical_charts/ibex_medical_chart/patient_info/weight                                                                                                                                                                                                                                                                                                                                                                                                                                                         				/ibex_medical_charts/ibex_medical_chart/@ibex
_46	Withdraw Consent to Release Information	/ibex_medical_charts/ibex_medical_chart/patient_info/withdraw_consent                                                                                                                                                                                                                                                                                                                                                                                                                                               				
_47	Patient Indicator	/ibex_medical_charts/ibex_medical_chart/patient_info/patient_alert                                                                                                                                                                                                                                                                                                                                                                                                                                                  				
_48	Name Indicator	/ibex_medical_charts/ibex_medical_chart/patient_info/name_alert                                                                                                                                                                                                                                                                                                                                                                                                                                                     				
_49	Obscure name on Tracking Board	/ibex_medical_charts/ibex_medical_chart/patient_info/obscure_name                                                                                                                                                                                                                                                                                                                                                                                                                                                   				
_50	Attending Doctor (id&name)	/ibex_medical_charts/ibex_medical_chart/patient_info/attdoc/id                                                                                                                                                                                                                                                                                                                                                                                                       	/ibex_medical_charts/ibex_medical_chart/patient_info/attdoc/name                                                                                                                                                                                                                                                                                                                                                                                                       			
_51	Badge Number	/ibex_medical_charts/ibex_medical_chart/patient_info/badge                                                                                                                                                                                                                                                                                                                                                                                                                                                          				
_52	Admitting Doctor (id&name)	/ibex_medical_charts/ibex_medical_chart/patient_info/admdoc/id                                                                                                                                                                                                                                                                                                                                                                                                       	/ibex_medical_charts/ibex_medical_chart/patient_info/admdoc/name                                                                                                                                                                                                                                                                                                                                                                                                       			
_53	Referring Doctor (id&name)	/ibex_medical_charts/ibex_medical_chart/patient_info/refdoc/id                                                                                                                                                                                                                                                                                                                                                                              	/ibex_medical_charts/ibex_medical_chart/patient_info/refdoc/name                                                                                                                                                                                                                                                                                                                                                                              			
_54	Doctor (id&lastname&firstname)	/ibex_medical_charts/ibex_medical_chart/patient_info/doctor/user/@hospid                                                                                                                                                                                                                                                                                                                                                                                             	/ibex_medical_charts/ibex_medical_chart/patient_info/doctor/user                                                                                                                                                                                                                                                                                                                                                                                             			
_54npi	Doctor NPI	/ibex_medical_charts/ibex_medical_chart/patient_info/doctor/user/@npi                                                                                                                                                                                                                                                                                                                                                                                     				
_55	Resident (id&lastname&firstname)	/ibex_medical_charts/ibex_medical_chart/patient_info/resident/user/@hospid                                                                                                                                                                                                                                                                                                                                                                                           	/ibex_medical_charts/ibex_medical_chart/patient_info/resident/user			
_55npi	Resident NPI	/ibex_medical_charts/ibex_medical_chart/patient_info/resident/user/@npi				
_56	Dr Extender (id&lastname&firstname)	/ibex_medical_charts/ibex_medical_chart/patient_info/drextender/user/@hospid                                                                                                                                                                                                                                                                                                                                                                                         	/ibex_medical_charts/ibex_medical_chart/patient_info/drextender/user   			
_56npi	Dr Extender NPI	/ibex_medical_charts/ibex_medical_chart/patient_info/drextender/user/@npi   				
_57	Primary Nurse (id&lastname&firstname)	/ibex_medical_charts/ibex_medical_chart/patient_info/primarynurse/user/@hospid                                                                                                                                                                                                                                                                                                                                                                                       	/ibex_medical_charts/ibex_medical_chart/patient_info/primarynurse/user                                                                                                                                                                                                                                                                                                                                                                                       			
_58	Nurse Extender (id&lastname&firstname)	/ibex_medical_charts/ibex_medical_chart/patient_info/extender/user/@hospid                                                                                                                                                                                                                                                                                                                                                                                           	/ibex_medical_charts/ibex_medical_chart/patient_info/extender/user                                                                                                                                                                                                                                                                                                                                                                                           			
_59	Triage nurse (id&lastname&firstname)	/ibex_medical_charts/ibex_medical_chart/patient_info/triagenurse/user/@hospid                                                                                                                                                                                                                                                                                                                                                                                        	/ibex_medical_charts/ibex_medical_chart/patient_info/triagenurse/user			
_60	Charge nurse (id&lastname&firstname)	/ibex_medical_charts/ibex_medical_chart/patient_info/chargenurse/user/@hospid                                                                                                                                                                                                                                                                                                                                                                                        	/ibex_medical_charts/ibex_medical_chart/patient_info/chargenurse/user                                                                                                                                                                                                                                                                                                                                                                                        			
_61	Triage Transfer	/ibex_medical_charts/ibex_medical_chart/patient_info/triage_trans/code                                                                                                                                                                                                                                                                                                                                                                                               	/ibex_medical_charts/ibex_medical_chart/patient_info/triage_trans/desc                                                                                                                                                                                                                                                                                                                                                                                               			
_62	Admit Area	/ibex_medical_charts/ibex_medical_chart/patient_info/admitarea                                                                                                                                                                                                                                                                                                                                                                                                                                                      				
_63	Admit Room	/ibex_medical_charts/ibex_medical_chart/patient_info/admitroom                                                                                                                                                                                                                                                                                                                                                                                                                                                      				
_64	Admit	/ibex_medical_charts/ibex_medical_chart/patient_info/admit_source/code                                                                                                                                                                                                                                                                                                                                                                                                 	/ibex_medical_charts/ibex_medical_chart/patient_info/admit_source/desc                                                                                                                                                                                                                                                                                                                                                                                                 			
_65	Payment	/ibex_medical_charts/ibex_medical_chart/patient_info/payment/code                                                                                                                                                                                                                                                                                                                                                                                                          	/ibex_medical_charts/ibex_medical_chart/patient_info/payment/desc                                                                                                                                                                                                                                                                                                                                                                                                          			
_66	Disposition Transfer	/ibex_medical_charts/ibex_medical_chart/patient_info/disposition_trans/code                                                                                                                                                                                                                                                                                                                                                                                         	/ibex_medical_charts/ibex_medical_chart/patient_info/disposition_trans/desc                                                                                                                                                                                                                                                                                                                                                                                          			
_67	Disposition Condition	/ibex_medical_charts/ibex_medical_chart/patient_info/disposition_cond/code                                                                                                                                                                                                                                                                                                                                                                                                 	/ibex_medical_charts/ibex_medical_chart/patient_info/disposition_cond/desc                                                                                                                                                                                                                                                                                                                                                                                                 			
_671	Disposition Code	/ibex_medical_charts/ibex_medical_chart/patient_info/disposition/code                                                                                                                                                                                                                                                                                                                                                                                         	/ibex_medical_charts/ibex_medical_chart/patient_info/disposition/desc                                                                                                                                                                                                                                                                                                                                                                                          			
_672	Disposition Type	/ibex_medical_charts/ibex_medical_chart/patient_info/disposition_type/code                                                                                                                                                                                                                                                                                                                                                                                         	/ibex_medical_charts/ibex_medical_chart/patient_info/disposition_type/desc                                                                                                                                                                                                                                                                                                                                                                                          			
_68	Remove from ER	/ibex_medical_charts/ibex_medical_chart/patient_info/exit_date                                                                                                                                                                                                                                                                                                                                                                                                                                                     				
_69	Triage Date	/ibex_medical_charts/ibex_medical_chart/chart/entry[section="TRIAGE" and sub_section="ADMISSION"]/timestamp                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 				
_70	Custom Insurance Id	/ibex_medical_charts/ibex_medical_chart/@custom_insurance_id                                                                                                                                                                                                                                                                                                                                                                                                                                         				
_85	Timer - RN Notes	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="R" and sub_type="200"]                                                                                                                                                                              				
_89	Timer - RN Remove from ER	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="R" and sub_type="210"]                                                                                                                                                                              				
_93	Timer - RN Flowsheet	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="R" and sub_type="400"]                                                                                                                                                                              				
_97	Timer - Time of Ambulance	/ibex_medical_charts/ibex_medical_chart/timers/timer[type="S" and sub_type="2"]                                                                                                                                                                                				
_a136	Vitals - All Sets list	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field/*                                                                                                                                                                                                                                                                                                                                                                                                                    				/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field/*/../../../entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                              
_c68	Custom Code 1	/ibex_medical_charts/ibex_medical_chart/patient_info/custom_indicators/custom_indicator[starts-with(type,"ANY1_")]/value                                                                                                                                                                                                                                                                                                                                             	/ibex_medical_charts/ibex_medical_chart/patient_info/custom_indicators/custom_indicator[starts-with(type,"ANY1_")]/description                                                                                                                                                                                                                                                                                                                                              			
_c69	Custom Code 2 	/ibex_medical_charts/ibex_medical_chart/patient_info/custom_indicators/custom_indicator[starts-with(type,"ANY2_")]/value                                                                                                                                                                                                                                                                                                                                        	/ibex_medical_charts/ibex_medical_chart/patient_info/custom_indicators/custom_indicator[starts-with(type,"ANY2_")]/description			
_c70	Custom Code 3	/ibex_medical_charts/ibex_medical_chart/patient_info/custom_indicators/custom_indicator[starts-with(type,"ANY3_")]/value                                                                                                                                                                                                                                                                                                                                          	/ibex_medical_charts/ibex_medical_chart/patient_info/custom_indicators/custom_indicator[starts-with(type,"ANY3_")]/description     			
_c71	Custom Code 4	/ibex_medical_charts/ibex_medical_chart/patient_info/custom_indicators/custom_indicator[starts-with(type,"ANY4_")]/value                                                                                                                                                                                                                                                                                                                                           	/ibex_medical_charts/ibex_medical_chart/patient_info/custom_indicators/custom_indicator[starts-with(type,"ANY4_")]/description     			
_c72	Custom Code 5	/ibex_medical_charts/ibex_medical_chart/patient_info/custom_indicators/custom_indicator[starts-with(type,"ANY5_")]/value                                                                                                                                                                                                                                                                                                                                           	/ibex_medical_charts/ibex_medical_chart/patient_info/custom_indicators/custom_indicator[starts-with(type,"ANY5_")]/description     			
_c73	Custom Code 6	/ibex_medical_charts/ibex_medical_chart/patient_info/custom_indicators/custom_indicator[starts-with(type,"ANY6_")]/value                                                                                                                                                                                                                                                                                                                                          	/ibex_medical_charts/ibex_medical_chart/patient_info/custom_indicators/custom_indicator[starts-with(type,"ANY6_")]/description     			
_c74	Custom Code 7	/ibex_medical_charts/ibex_medical_chart/patient_info/custom_indicators/custom_indicator[starts-with(type,"ANY7_")]/value                                                                                                                                                                                                                                                                                                                                             	/ibex_medical_charts/ibex_medical_chart/patient_info/custom_indicators/custom_indicator[starts-with(type,"ANY7_")]/description     			
_c75	Custom Code 8	/ibex_medical_charts/ibex_medical_chart/patient_info/custom_indicators/custom_indicator[starts-with(type,"ANY8_")]/value                                                                                                                                                                                                                                                                                                                                                	/ibex_medical_charts/ibex_medical_chart/patient_info/custom_indicators/custom_indicator[starts-with(type,"ANY8_")]/description     			
_ci20	Custom Indicators	/ibex_medical_charts/ibex_medical_chart/patient_info/custom_indicators				
_f135	Vitals - First Set list	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field/*                                                                                                                                                                                                                                                                                                                                                                                                    				/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_l137	Vitals - Last Set list	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field/*                                                                                                                                                                                                                                                                                                                                                                                                 				/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_a161	Vitals - All Blood Pressures list	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field[name="BP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field[name="BP"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                                    
_a162	Vitals - All Temperatures list	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                                    
_a163	Vitals - All Pulse list	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                                    
_a164	Vitals - All Respiration Rates list	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                                    
_a165	Vitals - All Oxygen Saturations list	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field[name="O2"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field[name="O2"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                                    
_a166	Vitals - All Times list	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field[name="TIME"]/value				/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                                    
_a167	Vitals - All Pain Values list	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                                    
_a168	Vitals - All MAP Values list	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field[name="MAP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field[name="MAP"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                                    
_a169	Vitals - All End Title Co2 Values list	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field[name="END-TITLE-C02"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/field_group[@name="VITAL SIGNS"]/field[name="END-TITLE-C02"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                                    
_a162d	Vitals - All Temperatures list- deleted	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                                    
_a163d	Vitals - All Pulse list- deleted	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                                    
_a164d	Vitals - All Respiration Rates list- deleted	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                                    
_a165d	Vitals - All Oxygen Saturations list- deleted	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/field_group[@name="VITAL SIGNS"]/field[name="O2"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/field_group[@name="VITAL SIGNS"]/field[name="O2"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                                    
_a166d	Vitals - All Times list - deleted	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/field_group[@name="VITAL SIGNS"]/field[name="TIME"]/value				/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                                    
_a167d	Vitals - All Pain Values list - deleted	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                                    
_a168d	Vitals - All MAP Values list - deleted	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/field_group[@name="VITAL SIGNS"]/field[name="MAP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/field_group[@name="VITAL SIGNS"]/field[name="MAP"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                                    
_a169d	Vitals - All End Title Co2 Values list - deleted	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/field_group[@name="VITAL SIGNS"]/field[name="END-TITLE-C02"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/field_group[@name="VITAL SIGNS"]/field[name="END-TITLE-C02"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                                                    
_f168	Vitals - First Blood Pressure	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="BP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="BP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f168_attr	Vitals - First Blood Pressure attribute	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="BP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="BP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f168_attr2	Vitals - First Blood Pressure attribute 2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="BP"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="BP"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f169	Vitals - First Temperature	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f169_attr	Vitals - First Temperature attribute	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f169_attr2	Vitals - First Temperature attribute 2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f170	Vitals - First Pulse	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f170_attr	Vitals - First Pulse attribute	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f170_attr2	Vitals - First Pulse attribute 2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f171	Vitals - First Oxygen Saturation	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="O2"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="O2"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f171_attr	Vitals - First Oxygen Saturation attribute	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="O2"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="O2"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f171_attr2	Vitals - First Oxygen Saturation attribute 2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="O2"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="O2"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f172	Vitals - First Respiration Rate	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f172_attr	Vitals - First Respiration Rate attribute	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f172_attr2	Vitals - First Respiration Rate attribute 2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f173	Vitals - First Time	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="TIME"]/value				/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f174	Vitals - First Pain Value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f174_attr	Vitals - First Pain Value attribute	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f174_attr2	Vitals - First Pain Value attribute 2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f191	Vitals - First MAP	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="MAP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="MAP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f191_attr	Vitals - First MAP attribute	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="MAP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="MAP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f191_attr2	Vitals - First MAP attribute 2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="MAP"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="MAP"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f193	Vitals - First End Title Co2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="END-TITLE-C02"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="END-TITLE-C02"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f193_attr	Vitals - First End Title Co2 attribute	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="END-TITLE-C02"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="END-TITLE-C02"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f193_attr2	Vitals - First End Title Co2 attribute 2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="END-TITLE-C02"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/field_group[@name="VITAL SIGNS"]/field[name="END-TITLE-C02"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[1]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                 
_f177	Vitals - Last Blood Pressure	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="BP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="BP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f177_attr	Vitals - Last Blood Pressure attribute	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="BP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="BP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f177_attr2	Vitals - Last Blood Pressure attribute 2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="BP"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="BP"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f178	Vitals - Last Respiration Rate	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f178_attr	Vitals - Last Respiration Rate attribute	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f178_attr2	Vitals - Last Respiration Rate attribute 2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f179	Vitals - Last Oxygen Saturation	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="O2"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="O2"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f179_attr	Vitals - Last Oxygen Saturation attribute	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="O2"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="O2"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f179_attr2	Vitals - Last Oxygen Saturation attribute 2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="O2"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="O2"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f180	Vitals - Last Pain Value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f180_attr	Vitals - Last Pain Value attribute	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f180_attr2	Vitals - Last Pain Value attribute 2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f181	Vitals - Last Time	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="TIME"]/value				/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f175	Vitals - Last Temperature	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f175_attr	Vitals - Last Temperature attribute 	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f175_attr2	Vitals - Last Temperature attribute 2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f175d	Vitals - Last Temperature - deleted	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="TEMP"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f176	Vitals - Last Pulse	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f176_attr	Vitals - Last Pulse attribute 	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f176_attr2	Vitals - Last Pulse attribute 2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f176d	Vitals - Last Pulse- deleted	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="PULSE"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f177d	Vitals - Last Blood Pressure- deleted	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="BP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="BP"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f178d	Vitals - Last Respiration Rate- deleted	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="RESP"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f179d	Vitals - Last Oxygen Saturation- deleted	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="O2"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="O2"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f180d	Vitals - Last Pain Value- deleted	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="PAIN"]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/inactive_entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f192	Vitals - Last MAP	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="MAP"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="MAP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f192_attr	Vitals - Last MAP attribute	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="MAP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="MAP"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f192_attr2	Vitals - Last MAP attribute 2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="MAP"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="MAP"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f194	Vitals - Last End Title Co2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="END-TITLE-C02"]/value	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="END-TITLE-C02"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f194_attr	Vitals - Last End Title Co2 attribute	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="END-TITLE-C02"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="END-TITLE-C02"]/attributes/attribute[./attribute_type[text() = 'Primary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_f194_attr2	Vitals - Last End Title Co2 attribute 2	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="END-TITLE-C02"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_id	/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/field_group[@name="VITAL SIGNS"]/field[name="END-TITLE-C02"]/attributes/attribute[./attribute_type[text() = 'Secondary']]/attribute_name			/ibex_medical_charts/ibex_medical_chart/flowsheet/entry[position()=last()]/entry_timestamp                                                                                                                                                                                                                                                                                                                                                                                           
_01pp	Presenting Problems	/ibex_medical_charts/ibex_medical_chart/chart/entry[@num="221" and section="PRESENTING PROBLEM"]/data/text				
_p189	Admission Request Time - First	/ibex_medical_charts/ibex_medical_chart/chart/entry[@num="223" and sub_section="ENTRY"][position()=1]/entry_timestamp				
_p190	Admission Cancel Time - First	/ibex_medical_charts/ibex_medical_chart/chart/entry[@num="223" and sub_section="CANCEL" ][position()=1]/entry_timestamp				
_100	Facility Name 	/ibex_medical_charts/ibex_medical_chart/@site_name				
_200	Lab Order	/ibex_medical_charts/ibex_medical_chart/orders/order[type="210" and interface_type = "L"]/cpt	/ibex_medical_charts/ibex_medical_chart/orders/order[type="210" and interface_type = "L"]/order_description			
_201	Lab Order Provider	/ibex_medical_charts/ibex_medical_chart/orders/order[type="210" and interface_type = "L"]/ordering_doctor/@npi	/ibex_medical_charts/ibex_medical_chart/orders/order[type="210" and interface_type = "L"]/ordering_doctor			
_250	Radiology Order	/ibex_medical_charts/ibex_medical_chart/orders/order[type="210" and interface_type = "X"]/cpt	/ibex_medical_charts/ibex_medical_chart/orders/order[type="210" and interface_type = "X"]/order_description			
_251	Radiology Order Provider	/ibex_medical_charts/ibex_medical_chart/orders/order[type="210" and interface_type = "X"]/ordering_doctor/@npi	/ibex_medical_charts/ibex_medical_chart/orders/order[type="210" and interface_type = "X"]/ordering_doctor			
_p182                                                                                                                                                                                                                              	Previous Medical History - Complete       	/ibex_medical_charts/ibex_medical_chart/chart/entry[@num="3" and sub_section="MEDICAL HISTORY"]/entry_timstamp				
_p183                                                                                                                                                                                                                                           	Previous Surgical History - Complete 	/ibex_medical_charts/ibex_medical_chart/chart/entry[@num="3" and [starts-with(sub_section,"SURGICAL HISTORY")/entry_timestamp				
_p184     	Present on Admission notes - Complete                                                                                                                                                                                                                          					
_p185                                                                                                                                                                                                    	Previous Medical History - Complete Entry Text                    	/ibex_medical_charts/ibex_medical_chart/chart/entry[@num="3" and sub_section="MEDICAL HISTORY"]/entry_text				
_p186                                                                                                                                                                                                            	Previous Surgical History - Complete Entry Text             	/ibex_medical_charts/ibex_medical_chart/chart/entry[@num="3" and [starts-with(sub_section,"SURGICAL HISTORY")/entry_text				
_p187                                                                                                                                                                                                               	Present on Admission notes - Complete Entry Text           					
_p188 	Time of 12 lead EKG interpretation	/ibex_medical_charts/ibex_medical_chart/chart/entry[@num="201" and sub_section="12 LEAD EKG INTERPRETATION"][position()=1]/entry_timestamp				
_01pl	Problem List	/ibex_medical_charts/ibex_medical_chart/problem_list				
23	PMHx: Shunt VP					
34	PMHx: Strep					
35	PMHx: Strep Throat					
42	PMHx: AIDS					
43	PMHx: HIV					
45	PMHx: Polio					
52	PMHx: Chicken Pox					
53	PMHx: Shingles					
54	PMHx: Herpes Simplex					
55	PMHx: Herpes Zoster					
75	PMHx: Mononucleosis					
91	PMHx: Syphilis					
98	PMHx: Gonorrhea					
119	PMHx: TB					
130	PMHx: CNS Toxoplasmosis					
131	PMHx: Trichomonas					
135	PMHx: Sarcoidosis					
146	PMHx: Oropharyngeal Malignancy					
150	PMHx: Esophageal Malignancy					
151	PMHx: Gastric Malignancy					
154	PMHx: Rectal Malignancy					
156	PMHx: Gallbladder Malignancy					
157	PMHx: Pancreas Malignancy					
160	PMHx: Nasal Malignancy					
161	PMHx: Laryngeal Malignancy					
172	PMHx: Melanoma					
183	PMHx: Ovarian Malignancy					
185	PMHx: Prostate Malignancy					
189	PMHx: Kidney Malignancy					
190	PMHx: Renal Malignancy					
194	PMHx: Adrenal Malignancy					
195	PMHx: Head and Neck Malignancy					
197	PMHx: Lung Malignancy					
249	PMHx: Diabetes					
250	PMHx: Diabetes - IDDM 					
251	PMHx: Diabetes - NIDDM -type 2					
252	PMHx: Hyperparathyroidism					
253	PMHx: Diet Controlled Diabetes					
255	PMHx: Hyperadrenalism (Cushings)					
263	Summary of Care printed /provided					
286	PMHx: Hemophilia A (classic)					
287	PMHx: Henoch-Schonlein Purpura					
290	PMHx: Dementia					
291	PMHx: ETOH Seizure					
300	PMHx: Anxiety					
303	PMHx: Alcoholism					
311	PMHx: Depression					
319	PMHx: Mental Retardation					
331	PMHx: Alzheimers 					
332	PMHx: Parkinsons Disease					
340	PMHx: Multiple Sclerosis					
344	PMHx: Quadraplegia 					
359	PMHx: Muscular Dystrophy					
366	PMHx: Cataract					
389	PMHx: Deafness					
410	PMHx: MI					
413	PMHx: Angina					
416	PMHx: Pulmonary Hypertension					
423	PMHx: Mitral Regurgitation					
424	PMHx: MVP					
425	PMHx: Cardiomyopathy					
428	PMHx: CHF					
430	PMHx: ICH spontaneous					
431	PMHx: ICH					
431	PMHx: Intracerebral Hemorrhage					
433	PMHx: Valve Replacement Heart					
436	PMHx: CVA					
442	PMHx: Ileostomy					
451	PMHx: Phlebitis					
452	PMHx: Shunt Dialysis					
463	PMHx: Tonsillitis (acute)					
464	PMHx: Tonsillitis					
466	PMHx: Bronchitis					
486	PMHx: Pneumonia					
492	PMHx: Emphysema					
493	PMHx: Asthma					
496	PMHx: COPD					
507	PMHx: Aspiration					
515	PMHx: Pulmonary Fibrosis					
535	PMHx: Gastritis					
540	PMHx: Eczema					
541	PMHx: Appendicitis					
556	PMHx: Colitis 					
560	PMHx: Intussusception					
574	PMHx: Cholelithiasis					
574	PMHx: Gallstones					
581	PMHx: Nephrotic Syndrome					
585	PMHx: Kidney Disease					
586	PMHx: Renal Failure					
592	PMHx: Kidney Stone					
617	PMHx: Endometriosis					
626	PMHx: Dysfunctional Uterine Bleeding					
634	PMHx: Miscarriage					
666	PMHx: Post Partum Hemorrhage					
690	PMHx: D&C					
696	PMHx: Psoriasis					
701	PMHx: Hepatitis A					
703	PMHx: Hepatitis B					
710	PMHx: Lupus					
724	PMHx: Spinal Stenosis					
740	PMHx: C-Section					
794	PMHx: HPV					
796	PMHx: RSV					
852	PMHx: Subarachnoid Hemorrhage					
853	PMHx: ICH secondary to trauma					
900	PMHx: CHI (Closed Head Injury)					
999	PMHx: Venereal Disease					
1122	PMHx: TB Lung Cavity					
1231	PMHx: Cysticercosis					
1363	PMHx: Pneumocystosis					
1598	PMHx: Gastrointestinal Malignancy					
1696	Expiration -Patient pronounced checkbox					
1702	PMHx: Spine Malignancy					
1739	PMHx: Skin Cancer					
1769	PMHx: Kaposi's					
1809	PMHx: Cervical Malignancy 					
1839	PMHx: Uterine Malignancy					
1877	PMHx: Testicular Malignancy					
1975	PMHx: Colon Malignancy					
1977	PMHx: Liver Malignancy					
1983	PMHx: Brain Malignancy					
1985	PMHx: Bone Malignancy					
2012	PMHx: Sarcoma					
2028	PMHx: Lymphoma					
2030	PMHx: Multiple Myeloma					
2089	PMHx: Leukemia					
2189	PMHx: Fibroids Uterus					
2189	PMHx: Uterine Fibroid					
2420	PMHx: Graves Disease					
2429	PMHx: Hyperthyroidism					
2449	PMHx: Hypothyroidism					
2512	PMHx: Hypoglycemia					
2521	PMHx: Hypoparathyroidism					
2534	PMHx: Pituitary Disorder					
2553	PMHx: Hyperadrenalism (Addisons)					
2554	PMHx: Hypoadrenalism					
2556	PMHx: Pheochromocytoma					
2564	PMHx: Polycystic Ovary Disease					
2592	PMHx: Carcinoid 					
2720	PMHx: High Cholesterol					
2723	PMHx: Angioplasty					
2724	PMHx: Hyperlipidemia					
2749	PMHx: Gout					
2824	PMHx:Sickle Beta Thalassemia					
2825	PMHx: Sickle Trait					
2826	PMHx: Sickle Cell					
2827	PMHx: Thalassemia					
2859	PMHx: Anemia					
2861	PMHx: Hemophilia B (Christmas disease)					
2864	PMHx: Von Willebrands Disease					
2873	PMHx: Idiopathic Thrombocytopenic Purpura					
2959	PMHx: Schizophrenia					
2990	PMHx: Autism					
2998	PMHx: Asperger Syndrome					
3109	PMHx: Organic Brain Syndrome					
3140	PMHx: Attention Deficit Disorder (ADD)					
3208	PMHx: Meningitis-Bacterial					
3212	PMHx: Meningitis-Viral					
3229	PMHx: Meningitis					
3439	PMHx: Cerebral Palsy					
3441	PMHx: Paraplegia					
3449	PMHx: Paralysis					
3455	PMHx: Partial Complex Seizure					
3459	PMHx: Epilepsy					
3469	PMHx: Migraines					
3482	PMHx: Pseudotumor Cerebri					
3569	PMHx: Peripheral Neuropathy					
3572	PMHx: Neuropathy in Diabetes					
3580	PMHx: Myasthenia Gravis					
3632	PMHx: CMV Retinitis					
3650	PMHx: Glaucoma					
3694	PMHx: Blindness					
3801	PMHx: Otitis Externa					
3802	PMHx: Otitis					
3829	PMHx: Otitis Media					
3883	PMHx: Tinnitus					
3951	PMHx: Aortic Regurgitation					
3989	PMHx: Rheumatic Heart Disease					
4019	PMHx: Hypertension					
4240	PMHx: Heart Murmur					
4242	PMHx: Tricuspid Regurgitation					
4267	PMHx: WPW					
4271	PMHx: V Tach					
4275	PMHx: Cardiac Arrest 					
4276	PMHx: PVCs					
4279	PMHx: Arrhythmia					
4279	PMHx: Dysrhythmia					
4281	PMHx: Irregular Heart Beat					
4292	PMHx: Esophageal Dilation					
4294	PMHx: Pacemaker					
4331	PMHx: Carotid Plaques					
4359	PMHx: TIA 					
4373	PMHx: Aneurysm Nonruptured 					
4417	PMHx: Thoracoabdominal Aneurysm					
4419	PMHx: AAA					
4439	PMHx: Claudication					
4466	PMHx: Thrombotic Thrombocytopenic Purpura					
4502	PMHx: AICD					
4511	PMHx: DVT					
4542	PMHx: Varicose Leg Ulcer					
4560	PMHx: Esophageal Varices					
4644	PMHx: Croup					
4659	PMHx: Chronic URI					
4661	PMHx: Bronchiolitis					
4919	PMHx: Chronic Bronchitis 					
4960	PMHx: Reactive Airway Disease					
5119	PMHx: Pleural Effusion					
5185	PMHx: ARDS					
5303	PMHx: Esophageal Stricture					
5309	PMHx: Reflux Esophagus					
5339	PMHx: Peptic Ulcer Disease					
5370	PMHx: Pyloric Stenosis					
5529	PMHx: Hernia					
5533	PMHx: Hiatal Hernia					
5551	PMHx: Crohn's					
5568	PMHx: Ulcerative Colitis					
5602	PMHx: Volvulus					
5609	PMHx: Bowel Obstruction 					
5621	PMHx: Diverticulosis					
5641	PMHx: Irritable Bowel Syndrome					
5693	PMHx: Rectal Bleeding					
5696	PMHx: Colostomy					
5715	PMHx: Cirrhosis					
5719	PMHx: Liver Disease					
5733	PMHx: Hepatitis					
5740	PMHx: Cholecystitis					
5771	PMHx: Pancreatitis					
5780	PMHx: GI Bleed					
5790	PMHx: Celiac Disease					
5839	PMHx: Glomerulonephritis					
5856	PMHx: ESRD					
5859	PMHx: Renal Insufficiency					
5908	PMHx: Pyelonephritis					
5939	PMHx: Renal Disease					
5990	PMHx: UTI					
6019	PMHx: Prostatitis					
6049	PMHx: Epididymitis					
6049	PMHx: Orchitis					
6060	PMHx: Infertility					
6082	PMHx: Testicular Torsion					
6142	PMHx: TOA					
6149	PMHx: Pelvic Inflammatory Disease					
6202	PMHx: Ovarian Cysts					
6205	PMHx: Ovarian Torsion					
6284	PMHx: Suicidal Ideation					
6331	PMHx: Tubal Pregnancy					
6339	PMHx: Ectopic Pregnancy					
6954	PMHx: Discoid (cutaneous)					
7054	PMHx: Hepatitis C					
7070	PMHx: Decubitus Ulcers					
7071	PMHx: Leg Ulcers					
7101	PMHx: Scleroderma					
7103	PMHx: Dermatomyositis					
7104	PMHx: Polymyositis					
7109	PMHx: Connective Tissue Disorder					
7119	PMHx: Arthritis					
7140	PMHx: Rheumatoid Arthritis					
7143	PMHx: Juvenile Rheumatoid Arthritis					
7159	PMHx: Osteoarthritis					
7243	PMHx: Sciatica					
7245	PMHx: Chronic Back Pain					
7291	PMHx: Fibromyalgia					
7330	PMHx: Osteoporosis					
7452	PMHx: Tetralogy of Fallot					
7467	PMHx: Hypoplastic Left Heart Syndrome					
7471	PMHx: Coarctation					
7472	PMHx: Aortic Stenosis					
7513	PMHx: Hirschsprungs					
7533	PMHx: Horseshoe Kidney					
7568	PMHx: Ehlers Danlos					
7580	PMHx: Downs Syndrome					
7598	PMHx: Marfans					
7729	PMHx: ICH at birth					
7800	PMHx: Generalized Seizure					
7801	PMHx: Febrile Seizure					
7802	PMHx: Syncope					
7803	PMHx: Seizures					
7804	PMHx: Pseudo Seizure					
7805	PMHx: Apnea					
7806	PMHx: Sleep Apnea					
7824	PMHx: Jaundice					
7843	PMHx: Aphasia 					
7850	PMHx: Tachycardia					
7872	PMHx: Dysphagia					
7880	PMHx: Renal Colic					
7882	PMHx: Urinary Retention					
7963	PMHx: Low BP					
7998	PMHx: Chlamydia 					
8050	PMHx: Fx Vertebrae  - no cord inj					
8080	PMHx: Fracture Pelvis					
8120	PMHx: Fracture Humerus 					
8208	PMHx: Hip Fracture					
8208	PMHx: Fracture Hip					
8210	PMHx: Fracture Femur					
8220	PMHx: Fracture Patella					
8522	PMHx: Subdural Hematoma					
9181	PMHx: Corneal Abrasion					
9529	PMHx: Spinal Cord Injury					
9979	PMHx: High BP					
11289	PMHx: Upper Respiratory Candidiasis					
19881	PMHx: Breast Malignancy					
28263	PMHx: Sickle Cell C Disease					
28311	PMHx: Hemolytic Uremic Syndrome					
29680	PMHx: Bipolar Disorder					
29681	PMHx: Manic Depression					
30001	PMHx: Panic Attacks					
30752	PMHx: PICA					
31401	PMHx: ADHD					
34830	PMHx: Encephalopathy					
38630	PMHx: Labyrinthitis					
40402	PMHx: CRF					
41519	PMHx: Pulmonary Embolism					
42682	PMHx: Prolonged QT Syndrome					
42731	PMHx: A-Fib					
42741	PMHx: V Fib					
42781	PMHx: Bradycardia					
42789	PMHx: SVT					
43885	PMHx: Vertigo					
46430	PMHx: Epiglottitis					
47400	PMHx: Tonsillitis (chronic)					
47824	PMHx: Retropharyngeal Abscess					
52460	PMHx: TMJ Pain					
53011	PMHx: Reflux					
53081	PMHx: GERD					
53390	PMHx: Ulcer Peptic					
56211	PMHx: Diverticulitis					
56931	PMHx: Fistula Intestine					
001codestat	Code Status					
001fear	Abuse Assessment - Fearful behavior					
001neglct	Abuse Assessment - Signs of neglect					
001ptconfab	Abuse Assessment - Patient confirms abuse					
001susinj	Abuse Assessment - Injuries present					
3xmnflu	Flu vaccine UTD					
3xmnpneumo	Pneumococcal UTD					
3xmyflu	Flu vaccine NUTD					
3xmypneumo	Pneumococcal NUTD					
3xsy1smokep	Relevant Past History - Smoking					
A0264	Patient requested and was provided an electronic copy of Discharge Instructions					
A1	CVA evaluation 1a LOC 0=Alert,keenly,responsive					
A10	CVA evaluation 1c LOC 2=Performs neither task correctly					
A11	CVA evaluation2. Best Gaze 0=Normal- best gaze					
A12	CVA evaluation2. Best Gaze1=Partial gaze palsy					
A13	CVA evaluation2. Best Gaze 2=Forced deviation or total gaze paresis					
A14	CVA evaluation 3. Visual 0=No visual loss					
A15	CVA evaluation 3. Visual 1=Partial hemianopia					
A16	CVA evaluation 3. Visual 2=Complete hemianopia					
A17	CVA evaluation 3. Visual 3=Bilateral hemianopia (including blind)					
A18	CVA evaluation 4. Facial Palsy 0=Normal symmetrical movement					
A19	CVA evaluation 4. Facial Palsy 1=Minor paralysis					
A2	CVA evaluation 1a LOC 1=Not alert, but arousable by minor stimulation					
A20	CVA evaluation 4. Facial Palsy 2=Partial paralysis (total/near paralysis of lower face)					
A21	CVA evaluation 4. Facial Palsy 3=Complete paralysis of one or both sides (upper and lower)					
A22	CVA evaluation 5a. Motor Arm RightArm Right0=No drift, arm stays 90º/45º for full 10 seconds					
A23	CVA evaluation 5a. Motor Arm Right Arm Right1=Drift, arm drifts down but does not hit bed or other support					
A24	CVA evaluation 5a. Motor Arm Right Arm Right2=Some effort against gravity, drifts down to bed or support					
A25	CVA evaluation 5a. Motor Arm Right Arm Right3=No effort against gravity, arm falls to bed or support					
A26	CVA evaluation 5a. Motor Arm Right Arm Right4=No movement					
A27	CVA evaluation 5a. Motor Arm Right Arm Right9=Amputation, joint fusion					
A28	CVA evaluation 5b. Motor Arm Left Arm Left0=No drift, arm stays 90º/45º for full 10 seconds					
A29	CVA evaluation 5b. Motor Arm Left Arm Left1=Drift, arm drifts down but does not hit bed or other support					
A3	CVA evaluation 1a LOC 2=Not alert, requires repeated stimulation to attend					
A30	CVA evaluation 5b. Motor Arm Left Arm Left2=Some effort against gravity, drifts down to bed or support					
A31	CVA evaluation 5b. Motor Arm Left  Arm Left3=No effort against gravity, arm falls to bed or support					
A32	CVA evaluation 5b. Motor Arm Left  Arm Left4=No movement					
A33	CVA evaluation 5b. Motor Arm Left Arm Left9=Amputation, joint fusion					
A34	CVA evaluation 6.a Motor left Leg left Leg0=No drift, leg stays at 30 degrees for full five seconds					
A35	CVA evaluation 6.a Motor left Leg1=Drift, leg drifts down but does not hit bed or other support					
A36	CVA evaluation 6.a Motor left Leg2=Some effort against gravity, drifts down to bed or support					
A37	CVA evaluation 6.a Motor left Leg3=No effort against gravity, arm falls to bed or support					
A38	CVA evaluation 6.a Motor left Leg4=No movement					
A39	CVA evaluation 6.a Motor left Leg9=Amputation, joint fusion					
A4	CVA evaluation 1a LOC 3=Responds only with reflex motor effects, totally unresponsive					
A40	CVA evaluation 6.a Motor right Leg0=No drift, leg stays at 30 degrees for full five seconds					
A41	CVA evaluation 6.a Motor right Leg1=Drift, leg drifts down but does not hit bed or other support					
A42	CVA evaluation 6.a Motor right Leg2=Some effort against gravity, drifts down to bed or support					
A43	CVA evaluation 6.a Motor right Leg3=No effort against gravity, arm falls to bed or support					
A44	CVA evaluation 6.a Motor right Leg4=No movement					
A45	CVA evaluation 6.a Motor right Leg9=Amputation, joint fusion					
A46	CVA evaluation 7. Limb Ataxia 0=Absent (if 0, go to question 8)					
A47	CVA evaluation 7. Limb Ataxia 1=Present in one limb					
A48	CVA evaluation 7. Limb Ataxia 2=Present in two limbs					
A49	CVA evaluation 8. Sensory 0=Normal, sensory loss					
A5	CVA evaluation 1b LOC 0=Answers both questions correctly					
A50	CVA evaluation 8. Sensory 1=Mild to moderate sensory loss; 					
A51	CVA evaluation 8. Sensory 2=Severe to total sensory loss; 					
A52	CVA evaluation 9. Best Language0=No aphasia; normal					
A53	CVA evaluation 9. Best Language 1=Mild to moderate aphasia; 					
A54	CVA evaluation 9. Best Language 2=Severe aphasia: patient''s response					
A55	CVA evaluation 9. Best Language 3=Mute, global aphasia: 					
A56	CVA evaluation 10. Dysarthria 0=Normal - Dysarthria					
A57	CVA evaluation 10. Dysarthria 1=Mild to moderate dysarthia: 					
A58	CVA evaluation 10. Dysarthria 2=Severe Dysarthria:					
A59	CVA evaluation 10. Dysarthria 9=Intubated or other physical barrier					
A6	CVA evaluation 1b LOC 1=Answers one question correctly (dysarthric, intubated)					
A60	CVA evaluation 11. Extinction and Inattention 0=Normal -  Extinction and Inattention					
A61	CVA evaluation 11. Extinction and Inattention 1=Visual, tactile, auditory, spatial or personal inattention or extinction to bilateral simultaneous simulation in one of the sensory modalities.					
A62	CVA evaluation 11. Extinction and Inattention 2=Profound hemi-inattention or extinction to more than one modality; does not recognize own hand or orients to only one side of space.					
A63	CVA evaluation total score					
A64	StO2					
A65	ScVO2					
A66	EtCO2 (ED)					
A67	CVP (mmHg)					
A68	Modified RASS					
A69	RN - CVA assessment tool - confirm time of onset or last seen normal 					
A69	CVA assessment tool-confirm time of onset or last seen normal 					
A7	CVA evaluation 1b LOC 2=Answers neither question correctly (aphasic, stupor)					
A70	Utilization RN assessment 					
A71	CVA assessment last seen well  = or less than 2 hrs pta					
A8	CVA evaluation 1c LOC  0=Performs both tasks correctly					
A9	CVA evaluation 1c LOC 1=Performs one task correctly					
DN1	Suspected catheter associated UTI - Yes					
DN10	Suspected S. aureus bacterema - no					
DN11	Suspected DVT -yes 					
DN12	Suspected DVT - no					
DN13	Suspected PE - yes 					
DN14	Suspected PE - no					
DN15	Pressure ulcers - yes 					
DN16	Pressure ulcers - no					
DN17	Core measures - pneumonia - O2 saturation measured  -Yes 					
DN18	Core measures - pneumonia - O2 saturation measured  -No 					
DN19	Core measures - pneumonia -Blood culture obtained prior to antibiotic  administration  - Yes 					
DN2	Suspected catheter associated UTI - no					
DN20	Core measures - pneumonia -Blood culture obtained prior to antibiotic  administration  - No					
DN21	Core measures - pneumonia - Blood and blood culture drawn at					
DN22	Core measures - pneumonia - Influenza vaccination status assessed - yes 					
DN23	Core measures - pneumonia - Influenza vaccination status assessed - No 					
DN24	Core measures - pneumonia - Influenza vaccination status assessed - UTD					
DN25	Core measures - pneumonia - Influenza vaccination status assessed -NUTD					
DN26	Core measures - pneumonia - Pneumococcal vaccination status assessed - Yes					
DN27	Core measures - pneumonia - Pneumococcal vaccination status assessed - no					
DN28	Core measures - pneumonia - Pneumococcal vaccination status assessed - UTD					
DN29	Core measures - pneumonia - Pneumococcal vaccination status assessed - NUTD					
DN3	Suspected central line associated blood stream infection - yes 					
DN30	Core measures - pneumonia - antibiotics given - ampicillin					
DN31	Core measures - pneumonia - antibiotics given - Amoxicillin					
DN32	Core measures - pneumonia - antibiotics given - Amoxicillin/Clavulanate					
DN33	Core measures - pneumonia - antibiotics given - azithromycin					
DN34	Core measures - pneumonia - antibiotics given -cefazolin					
DN35	Core measures - pneumonia - antibiotics given -ceftriaxone					
DN36	Core measures - pneumonia - antibiotics given - cephalexin					
DN37	Core measures - pneumonia - antibiotics given - ciprofloxacin					
DN38	Core measures - pneumonia - antibiotics given -clarithromycin					
DN39	Core measures - pneumonia - antibiotics given -doxycycline					
DN4	Suspected central line associated blood stream infection - no 					
DN40	Core measures - pneumonia - antibiotics given -gentamycin					
DN41	Core measures - pneumonia - antibiotics given -levofloxacin					
DN42	Core measures - pneumonia - antibiotics given -meronidazole					
DN43	Core measures - pneumonia - antibiotics given -penicillin					
DN44	Core measures - pneumonia - antibiotics given -tobramycin					
DN45	Core measures - pneumonia - antibiotics given -trimethoprim/sulfamethoxasole					
DN46	Core measures - pneumonia - antibiotics given  at					
DN47	Antibiotic given within 4 hours upon arrival					
DN48	Core measures - MI - Smoking history within past year assessed - yes					
DN49	Core measures - MI - Smoking history within past year assessed - No					
DN5	Suspected surgical site infection: mediastinits after CABG yes 					
DN50	Core measures - MI - ASA given within 24 hours of arrival - yes 					
DN51	Core measures - MI - ASA given within 24 hours of arrival - no					
DN52	Core measures - MI - Beta blocker given within 24 hours of arrival - yes					
DN53	Core measures - MI - Beta blocker given within 24 hours of arrival - no					
DN54	Core measures - MI - Thrombolytics given within 30 minutes of arrival - yes					
DN55	Core measures - MI - Thrombolytics given within 30 minutes of arrival - no					
DN56	Core measures - MI - Previous assessment for LVSD reviewed - yes 					
DN57	Core measures - MI - Previous assessment for LVSD reviewed - no					
DN58	Core measures - CHF -  Previous assessment for LVSD reviewed - yes 					
DN59	Core measures - CHF -  Previous assessment for LVSD reviewed - No					
DN6	Suspected surgical site infection: mediastinits after CABG no					
DN60	Core measures - CHF - Smoking history within past year assessed - yes					
DN61	Core measures - CHF - Smoking history within past year assessed - NO					
DN62	Smoking cessation counseling given - no					
DN63	Smoking and Tobacco use cessation counseling - Intermediate, greater than 3 minutes up to 10 minutes					
DN64	Smoking and Tobacco use cessation counseling - Intensive, greater than 10 minutes  					
DN65	Alcohol and/or substance (other than tobacco) abuse structured screening - Services 15 to 30 minutes					
DN66	Alcohol and/or substance (other than tobacco) abuse structured screening - Services greater than 30 minutes 					
DN67	1 self limited problem - doctors notes					
DN68	2 or more self limited problems- doctors notes					
DN69	1 stable established problem- doctors notes					
DN7	Suspected ventilator associated pneumonia - yes 					
DN70	2 stable established problems- doctors notes					
DN71	3 stable established problems- doctors notes					
DN72	4 stable established problems- doctors notes					
DN73	1 worsening established problem- doctors notes					
DN74	2 worsening established problems- doctors notes					
DN75	3 worsening established problems- doctors notes					
DN76	4 worsening established problems- doctors notes					
DN77	1 new problem without workup- doctors notes					
DN78	2 new problems without workup- doctors notes					
DN79	3 new problems without workup - doctors notes					
DN8	Suspected ventilator associated pneumonia -no					
DN80	4 new problems without workup- doctors notes					
DN81	1 new problem more workup- doctors notes					
DN82	2 new problems more workup- doctors notes					
DN83	3 new problems more workup- doctors notes					
DN84	4 new problems more workup- doctors notes					
DN85	Lab data reviewed -doctors notes data reviewed 					
DN86	X-ray data reviewed-doctors notes data reviewed 					
DN87	EKG reviewed-doctors notes data reviewed 					
DN88	Old medical records obtained-doctors notes data reviewed 					
DN89	Old medical records reviewed -doctors notes data reviewed 					
DN9	Suspected S. aureus bacterema - yes 					
DN90	Discussed with primary care physician -doctors notes data reviewed 					
DN91	Discussed with family -doctors notes data reviewed 					
DN92	Discussed with consultants-doctors notes data reviewed 					
DN93	Minimal level of risk - doctors notes level of risk					
DN94	Low level of risk - doctors notes level of risk					
DN95	Moderate level of risk - doctors notes level of risk					
DN96	High level of risk - doctors notes level of risk					
DN97	Doctors notes mdm  free text box 					
FSH1	PMHX Social history  free text box					
FSH10	smoking - quit < 10 yrs ago					
FSH11	smoking - quit < 1 yr ago					
FSH12	Denies alcohol					
FSH13	alcohol - socially					
FSH14	alcohol - daily					
FSH15	alcohol - > 5 drinks daily					
FSH16	alcohol - > 10 drinks daily					
FSH17	alcohol - > 15 drinks daily					
FSH2	PMHX family history free text box					
FSH20	Former tobacco user, never smoked cigarettes; 					
FSH21	Current tobacco user, never smoked cigarettes; 					
FSH22	Current tobacco user, quit smoking cigarettes less than or equal to 12 months ago;					
FSH23	Current tobacco user, quit smoking cigarettes greater than 12 months ago					
FSH3	PMHX psych history free text box					
FSH5	smoking ppd 					
FSH6	smoking years					
FSH7	smoking cessation counseling given					
FSH9	smoking - quit > 10 yrs ago					
HP1	Suspected cause of death is unknown					
HP10	Suspected cause of death is smoke inhalation					
HP11	Suspected cause of death is drowned					
HP12	Other suspected cause of death is					
HP2	Suspected cause of death is medical illness					
HP3	Suspected cause of death is trauma					
HP4	Suspected cause of death is trauma - fall 					
HP5	Suspected cause of death is trauma - gsw					
HP6	Suspected cause of death is trauma - mva 					
HP7	Suspected cause of death is trauma - stabbing					
HP8	Suspected cause of death is trauma - fire					
HP9	Suspected cause of death is burn					
MDP1	tPA warranted 					
MDP2	tPA not warranted					
MDP3	time of death 					
med1	Administered Amount 					
med2	Administered Units 					
med3	Vaccine Lot Number 					
med4	Manufacturer Name 					
MH1	PMHX medical history notes free text box					
MH10	Sickle cell SS					
MH100	PMHX: facture to the fifth toe on the right foot					
MH101	PMHX: facture to the skull					
MH102	PMHX: facture to the mandible					
MH103	PMHX: facture to the orbit(s)					
MH104	PMHX: facture to the nose					
MH105	PMHX: facture to facial bones					
MH106	PMHX: facture to the cervical spine					
MH107	PMHX: facture to the thoracic spine					
MH108	PMHX: facture to the lumbar spine					
MH109	PMHX: facture to the sacrum					
MH11	Hemorrhagic cerebral vascular accident					
MH110	PMHX: facture to the coccyx					
MH111	PMHX: facture to the pelvis					
MH112	PMHX: benign prostatic hypertrophy					
MH113	PMHX: birthmarks					
MH114	PMHX: bursitis					
MH115	PMHX: carbuncles					
MH116	PMHX: carotid stenosis					
MH117	PMHX: carpal tunnel					
MH118	PMHX: chronic lymphocytic leukemia					
MH119	PMHX: chronic myelogenous leukemia					
MH12	helicobacter pylori					
MH120	PMHX: Discoid (systemic)					
MH121	PMHX: dysphasia					
MH122	PMHX: ectodermal dysplasia					
MH123	PMHX: end stage renal disease					
MH124	PMHX: epidermolysis bullosa					
MH125	PMHX: full thickness burns					
MH126	PMHX: furnuncles					
MH127	PMHX: hemolytic anemia					
MH128	PMHX: hemorrhoids					
MH129	PMHX: hidradenitis suppurativa					
MH13	ischemic cerebral vascular accident					
MH130	PMHX: high triglycerides					
MH131	PMHX: hypotension					
MH132	PMHX: ichthyosi					
MH133	PMHX: impetigo					
MH134	PMHX: iron deficiency anemia					
MH135	PMHX: Kaposi''s sarcoma					
MH136	PMHX: keratosis pilaris					
MH137	PMHX: leprosy					
MH138	PMHX: lower gastrointestinal bleed					
MH139	PMHX: Lyme''s disease					
MH14	renal failure on hemodialysis					
MH140	PMHX: molluscum contagiosum					
MH141	PMHX: multi-infarct dementia					
MH142	PMHX: Obesity					
MH143	PMHX: osteogenesis imperfecta					
MH144	PMHX: osteomyelitis					
MH145	PMHX: partial thickness burns					
MH146	PMHX: pemphigus vulgaris					
MH147	PMHX: peripheral vascular disease					
MH148	PMHX: pernicious anemia					
MH149	PMHX: pityriasis rosea					
MH15	renal failure on peritoneal dialysis					
MH150	PMHX: pityriasis veriscolor					
MH151	PMHX: pneumocystis pneumonia					
MH152	PMHX: poison ivy					
MH153	PMHX: poison oak					
MH154	PMHX: poison sumac					
MH155	PMHX: polycystic kidney					
MH156	PMHX: polymorphous light eruption					
MH157	PMHX: polymyalgia rheumatica					
MH158	PMHX: post-traumatic seizures					
MH159	PMHX: progressive multifocal leukoencephalopathy					
MH16	vascular disease					
MH161	PMHX: rosacea					
MH162	PMHX: rotator cuff injury					
MH163	PMHX: rubella					
MH164	PMHX: rubeola					
MH165	PMHX: sacroiliitis					
MH166	PMHX: scabies					
MH167	PMHX: septic arthritis					
MH168	PMHX: spinal stenosis					
MH169	PMHX: spondylolisthesis					
MH17	PMHX: dislocation to the left shoulder					
MH170	PMHX: squamous cell carcinoma					
MH171	PMHX: Stent					
MH172	PMHX: strep pharyngitis					
MH173	PMHX: superficial burns					
MH174	PMHX: tendonitis					
MH175	PMHX: thoracic aorta dissection					
MH176	PMHX: tinea capitus					
MH177	PMHX: tinea corporis					
MH178	PMHX: tinea cruris					
MH179	PMHX: tinea pedis					
MH18	PMHX: dislocation to the right shoulder					
MH180	PMHX: tremors					
MH181	PMHX: tuberculosis  currently under treatment					
MH182	PMHX: tuberculosis untreated					
MH183	PMHX: upper gastrointestinal bleed					
MH184	PMHX: vitiligo					
MH185	abortions:					
MH186	PMHX: acne vulgaris					
MH187	PMHX: acute lymphoblastic leukemia					
MH188	PMHX: acute myeloid leukemia					
MH189	PMHX: aneurysm					
MH19	PMHX: dislocation to the left elbow					
MH190	PMHX: ankylosing spondylitis					
MH191	PMHX: aplastic anemia					
MH192	PMHX: atopic dermatitis					
MH193	PMHX: basilar cell carcinoma					
MH194	Premature births:					
MH195	Term births:					
MH196	Gravida:					
MH197	Living births:					
MH198	Para:					
MH2	Relevant Past History - Chemo < 28 days 					
MH20	PMHX: dislocation to the right elbow					
MH21	PMHX: dislocation to the left wrist					
MH22	PMHX: dislocation to the right wrist					
MH23	PMHX: dislocation to the first finger on the lefthand					
MH24	PMHX: dislocation to the second finger on the lefthand					
MH25	PMHX: dislocation to the third finger on the lefthand					
MH26	PMHX: dislocation to the fourth finger on the lefthand					
MH27	PMHX: dislocation to the fifth finger on the lefthand					
MH28	PMHX: dislocation to the first finger on the righthand					
MH29	PMHX: dislocation to the second finger on the righthand					
MH3	Relevant Past History - Thyroid					
MH30	PMHX: dislocation to the third finger on the righthand					
MH31	PMHX: dislocation to the fourth finger on the righthand					
MH32	PMHX: dislocation to the fifth finger on the righthand					
MH33	PMHX: dislocation to the left hip					
MH34	PMHX: dislocation to the right hip					
MH35	PMHX: dislocation to the left knee					
MH36	PMHX: dislocation to the right knee					
MH37	PMHX: dislocation to the left ankle					
MH38	PMHX: dislocation to the right ankle					
MH39	PMHX: dislocation to the first toe on the left foot					
MH4	Relevant Past History - Cardiac					
MH40	PMHX: dislocation to the second toe on the left foot					
MH41	PMHX: dislocation to the third toe on the left foot					
MH42	PMHX: dislocation to the fourth toe on the left foot					
MH43	PMHX: dislocation to the fifth toe on the left foot					
MH44	PMHX: dislocation to the first toe on the right foot					
MH45	PMHX: dislocation to the second toe on the right foot					
MH46	PMHX: dislocation to the third toe on the right foot					
MH47	PMHX: dislocation to the fourth toe on the right foot					
MH48	PMHX: dislocation to the fifth toe on the right foot					
MH49	PMHX: facture to the left clavicle					
MH5	no history of diabetes					
MH50	PMHX: facture to the right clavicle					
MH51	PMHX: facture to the left shoulder					
MH52	PMHX: facture to the right shoulder					
MH53	PMHX: facture to the left humerus					
MH54	PMHX: facture to the right humerus					
MH55	PMHX: facture to the left elbow					
MH56	PMHX: facture to the right elbow					
MH57	PMHX: facture to the left radius					
MH58	PMHX: facture to the right radius					
MH59	PMHX: facture to the left ulna					
MH6	coronary artery disease					
MH60	PMHX: facture to the right ulna					
MH61	PMHX: facture to the left wrist					
MH62	PMHX: facture to the right wrist					
MH63	PMHX: facture to the left scaphoid					
MH64	PMHX: facture to the right scaphoid					
MH65	PMHX: facture to the lefthand					
MH66	PMHX: facture to the righthand					
MH67	PMHX: facture to the first finger on the lefthand					
MH68	PMHX: facture to the second finger on the lefthand					
MH69	PMHX: facture to the third finger on the lefthand					
MH7	gastroparesis					
MH70	PMHX: facture to the fourth finger on the lefthand					
MH71	PMHX: facture to the fifth finger on the lefthand					
MH72	PMHX: facture to the first finger on the righthand					
MH73	PMHX: facture to the second finger on the righthand					
MH74	PMHX: facture to the third finger on the righthand					
MH75	PMHX: facture to the fourth finger on the righthand					
MH76	PMHX: facture to the fifth finger on the righthand					
MH77	PMHX: facture to the left hip					
MH78	PMHX: facture to the right hip					
MH79	PMHX: facture to the left femur					
MH8	malabsorption					
MH80	PMHX: facture to the right femur					
MH81	PMHX: facture to the left knee					
MH82	PMHX: facture to the right knee					
MH83	PMHX: facture to the left tibia					
MH84	PMHX: facture to the right tibia					
MH85	PMHX: facture to the left fibula					
MH86	PMHX: facture to the right fibula					
MH87	PMHX: facture to the left  ankle					
MH88	PMHX: facture to the right ankle					
MH89	PMHX: facture to the left foot					
MH9	alcoholic hepatitis					
MH90	PMHX: facture to the right foot					
MH91	PMHX: facture to the first toe on the left foot					
MH92	PMHX: facture to the second toe on the left foot					
MH93	PMHX: facture to the third toe on the left foot					
MH94	PMHX: facture to the fourth toe on the left foot					
MH95	PMHX: facture to the fifth toe on the left foot					
MH96	PMHX: facture to the first toe on the right foot					
MH97	PMHX: facture to the second toe on the right foot					
MH98	PMHX: facture to the third toe on the right foot					
MH99	PMHX: facture to the fourth toe on the right foot					
PHX1	PMHX peds history free text box					
PHX10	PMHx: Complications at birth: required intubation					
PHX11	PMHx: Complications at birth: meconium aspiration					
PHX12	PMHx: Complications at birth: nuchal cord					
PHX13	PMHx: Complications at birth: preterm premature rupture of membranes					
PHX14	PMHx: Complications at birth: required resuscitation					
PHX15	PMHx: Complications at birth: shoulder dystocia					
PHX16	PMHx: Maternal infection: Chorioamnitis					
PHX17	PMHx: Maternal infection: herpes					
PHX18	PMHx: Maternal infection: HIV					
PHX19	PMHx: Maternal infection: Sepsis					
PHX2	PMHX ped female surg hx free text box					
PHX20	PMHx: atrial septal defect					
PHX21	PMHx: transposition					
PHX22	PMHx: ventricular septal defect					
PHX23	PMHx: strabismus					
PHX24	PMHx: thrush					
PHX25	PMHx: congenital adrenal hyperplasia					
PHX26	PMHx: hypo-pituitary					
PHX27	PMHx: precocious puberty					
PHX28	PMHx: Hirschprung''s					
PHX29	PMHx: Liver failure					
PHX3	PMHX ped male surg hx free text box					
PHX30	PMHx: short bowel syndrome					
PHX31	PMHx: Von Willebrand disease					
PHX32	PMHx: acute chest syndrome					
PHX33	PMHx: splenic sequestration					
PHX34	PMHx: pain crises					
PHX35	PMHx: Legg-Calve-Perthes					
PHX36	PMHx: Nursemaid''s elbow on the left					
PHX37	PMHx: Nursemaid''s elbow on the right					
PHX38	PMHx: Osgood-Schlatter					
PHX39	PMHx: treated scoliosis					
PHX4	PMHX Peds social hx free text box					
PHX40	PMHx: untreated scoliosis					
PHX41	PMHx: slipped capital femoral epiphysis on the left					
PHX42	PMHx: slipped capital femoral epiphysis on the right					
PHX43	PMHx: hydrocephalus					
PHX44	PMHx: respiratory syncytial virus					
PHX45	PMHx: posterior urethral valves					
PHX46	PMHx: hydronephrosis					
PHX47	PMHx: urinary reflux					
PHX48	PMHx: persistent ductus arteriosus					
PHX49	PMHx: G6PD deficiency					
PHX5	PMHx: Birth history:Vaginal deliver					
PHX50	chronic otitis media					
PHX51	recurrent otitis media					
PHX6	PMHx: Birth history: by cesarean section					
PHX7	PMHx: Birth history: full term pregnancy					
PHX8	PMHx: Birth history: prematurity					
PHX9	PMHx: Complications at birth: required hospitalization					
QSABUSESUSN	 Abuse Suspected?  No					
QSABUSESUSY	 Abuse Suspected? Yes					
QSAcquaintEMOTABUSE	Emotional Abuse Perpetrator - Acquaintance					
QSAcquaPHYSABUSE	Physical Abuse Perpetrator - Acquaintence					
QSAcquaSEXABUSE	Sexual Abuse Perpetrator -acquaintance					
QSDomVioConsent	What Referrals/Resources Provided - DV Consent					
QSNCOUNSELLING	Hx of Past or Present Abuse Counselling - no					
QSNEMOTABUSE	Hx of Emotional Abuse - no					
QSNOHIT	Physical Abuse - no hit					
QSNOKICK	Physical Abuse - not kicked					
QSNOPUNCH	Physical Abuse - No punch					
QSNOSTRANGLED	Physical Abuse -Not Strangled					
QSNPHYABUSE	Hx of Physical Abuse - no					
QSNSEXABUSE	Hx of Sexual Abuse - no					
QSPARENTEMOTABUSE	Emotional Abuse Perpetrator - parent					
QSPARENTPHYSABUSE	Physical Abuse Perpetrator - parent					
QSPARENTSEXABUSE	Sexual Abuse Perpetrator - parent					
QSPartnerEMOTABUSE	Emotional Abuse Perpetrator -Intimate Partner					
QSPartnerPHYSABUSE	Physical Abuse Perpetrator - intimate partner					
QSPartnerSEXABUSE	Sexual Abuse Perpetrator - intimate partner					
QSPoliceConsent	 What Referrals/Resources Provided -Police Consent					
QSRelativeEMOTABUSE	Emotional Abuse Perpetrator - relative					
QSRelativePHYSABUSE	Physical Abuse Perpetrator - relative					
QSRelativeSEXABUSE	Sexual Abuse Perpetrator -relative					
QSRESOURCECARD	What Referrals/Resources Provided - resource card					
QSSOCSVC	What Referrals/Resources Provided - social services					
QSStrangerEMOTABUSE	Emotional Abuse Perpetrator - Stranger					
QSStrangerPHYSABUSE	Physical Abuse Perpetrator - stranger					
QSStrangerSEXABUSE	Sexual Abuse Perpetrator - stranger					
QSYCOUNSELLING	Hx of Past or Present Abuse Counselling - yes					
QSYEMOTABUSE	Hx of Emotional Abuse - yes					
QSYesHit	Physical Abuse - hit					
QSYesKICK	Physical Abuse - kicked					
QSYesPUNCH	Physical Abuse - punched					
QSYPHYSABUSEAbuse	Hx of Physical Abuse - yes					
QSYSESABUSE	 Hx of Sexual Abuse - yes					
R415	Historian reports Flank Pain					
R416	Historian denies flank pain					
R417	Historian reports Blurred vision					
R418	Historian denies blurred vision					
R419	Historian reports Double vision					
R420	Historian denies double vision					
R421	Historian reports Abscess					
R422	Historian denies abscess					
R423	Historian reports URI Symptoms					
R424	Historian denies uri symptoms 					
Radin1	Interpreter ED physician - Plain film					
Radin10	Interpreter Radiologist- MRI					
Radin11	Interpreter Radiologist- Ultrasound					
Radin12	Interpreter Radiologist- VQ scan					
Radin13	Interpreter Consultant- Plain film					
Radin14	Interpreter Consultant- CT					
Radin15	Interpreter Consultant- IVP					
Radin16	Interpreter Consultant- MRI					
Radin17	Interpreter Consultant- Ultrasound					
Radin18	Interpreter Consultant- VQ scan					
Radin19	Compared with previous films					
Radin2	Interpreter ED physician - CT					
Radin20	Compared with previous films date					
Radin21	Notes section...Free text box					
Radin22	MRI brain positive free text 					
Radin23	CT brain postitive free text 					
Radin24	head - section free text 					
Radin25	CT interpretation completed within 45 PTA  - 					
Radin26	MRI interpretation completed within 45 PTA  - 					
Radin3	Interpreter ED physician - IVP					
Radin4	Interpreter ED physician - MRI					
Radin5	Interpreter ED physician - Ultrasound					
Radin6	Interpreter ED physician - VQ scan					
Radin7	Interpreter Radiologist- Plain film					
Radin8	Interpreter Radiologist- CT					
Radin9	Interpreter Radiologist- IVP					
Rallerg369	Historian denies eczema					
Rallerg370	Historian denies environmental allergies					
Rallerg371	Historian denies food allergies					
Rallerg372	Historian denies frequent infections					
Rallerg373	Historian denies hives					
Rallerg374	Historian denies poor healing					
Rallerg375	Historian denies sensitivity to pets					
Rallerg376	Historian reports eczema					
Rallerg377	Historian reports environmental allergies					
Rallerg378	Historian reports food allergies					
Rallerg379	Historian reports frequent infections					
Rallerg380	Historian reports hives					
Rallerg381	Historian reports pet sensitivities					
Rallerg382	Historian reports poor healing					
Rcardio100	Historian denies edema					
Rcardio101	Historian denies exercise intolerance					
Rcardio102	Historian denies feeding fatigue					
Rcardio103	Historian denies murmur					
Rcardio104	Historian denies orthopnea					
Rcardio105	Historian denies palpitations					
Rcardio106	Historian denies paroxysmal nocturnal dyspnea					
Rcardio107	Historian denies syncope					
Rcardio109	Historian reports chest pain					
Rcardio110	Historian reports diaphoresis					
Rcardio111	Historian reports dyspnea on exertion					
Rcardio112	Historian reports edema					
Rcardio114	Historian reports feeding fatigue					
Rcardio115	Historian reports murmur					
Rcardio116	Historian reports orthopnea					
Rcardio117	Historian reports palpitations					
Rcardio118	Historian reports paroxysmal nocturnal dyspnea					
Rcardio119	Historian reports syncope					
Rcardio91	chest pain radiation back to front 					
Rcardio92	chest pain radiation to arm					
Rcardio93	chest pain radiation to back					
Rcardio94	chest pain radiation to jaw					
Rcardio95	chest pain radiation to neck					
Rcardio96	no chest pain radiation					
Rcardio97	Historian denies chest pain					
Rcardio98	Historian denies diaphoresis					
Rcardio99	Historian denies dyspnea on exertion					
RCon1	Historian denies chills					
RCon10	Historian denies weight loss					
RCon11	Historian reports chills					
RCon12	Historian reports decrease activity					
RCon13	Historian reports fatigue					
RCon14	Historian reports fever					
RCon15	Historian reports fussiness					
RCon16	Historian reports lethargy					
RCon17	Historian reports malaise					
RCon2	Historian denies decrease activity					
RCon20	Historian reports weight loss					
RCon3	Historian denies fatigue					
RCon4	Historian denies fever					
RCon5	Historian denies fussiness					
RCon6	Historian denies lethargy					
RCon7	Historian denies malaise					
RCon8	Historian denies night sweats					
RCon9	Historian denies weakness					
Rendoc337	Historian denies abnormal onset of puberty					
Rendoc338	Historian denies cold intolerance					
Rendoc339	Historian denies goiter					
Rendoc340	Historian denies growth disturbances					
Rendoc341	Historian denies hair changes					
Rendoc342	Historian denies heat intolerance					
Rendoc343	Historian denies polydipsia					
Rendoc347	Historian reports abnormal onset of puberty					
Rendoc348	Historian reports cold intolerance					
Rendoc349	Historian reports goiter					
Rendoc350	Historian reports growth disturbances					
Rendoc351	Historian reports hair changes					
Rendoc352	Historian reports heat intolerance					
Rendoc353	Historian reports polydipsia					
Rendoc354	Historian reports polyuria					
Rendoc355	Historian reports skin changes					
Rent413	Historian reports dysphasia					
Rent45	Historian denies bad breath					
Rent46	Historian denies dental cavities					
Rent47	Historian denies drooling					
Rent48	Historian denies dysphasia					
Rent49	Historian denies dysphonia					
Rent50	Historian denies epistaxis					
Rent51	Historian denies foreign body					
Rent52	Historian denies gingival redness					
Rent53	Historian denies hearing changes					
Rent54	Historian denies malocclusion					
Rent55	Historian denies nasal congestion					
Rent56	Historian denies orthodontia					
Rent57	Historian denies otalgia					
Rent58	Historian denies otorrhea					
Rent59	Historian denies rhinorrhea					
Rent60	Historian denies sinus pain					
Rent61	Historian denies snoring					
Rent62	Historian denies sore throat					
Rent63	Historian denies stridor					
Rent64	Historian denies teething					
Rent65	Historian denies thrush					
Rent66	Historian denies tinnitus					
Rent67	Historian denies voice changes					
Rent68	Historian reports bad breath					
Rent69	Historian reports dental cavities					
Rent70	Historian reports drooling					
Rent72	Historian reports dysphonia					
Rent73	Historian reports epistaxis					
Rent74	Historian reports foreign body					
Rent75	Historian reports gingival redness					
Rent76	Historian reports hearing changes					
Rent77	Historian reports malocclusion					
Rent78	Historian reports nasal congestion					
Rent79	Historian reports orthodontia					
Rent80	Historian reports otalgia					
Rent81	Historian reports otorrhea					
Rent82	Historian reports rhinorrhea					
Rent83	Historian reports sinus pain					
Rent84	Historian reports snoring					
Rent85	Historian reports sore throat					
Rent86	Historian reports stridor					
Rent87	Historian reports teething					
Rent88	Historian reports thrush					
Rent89	Historian reports tinnitus					
Rent90	Historian reports voice changes					
Reye21	Historian denies eye discharge					
Reye22	Historian denies eye pain					
Reye23	Historian denies eye redness					
Reye24	Historian denies itching					
Reye25	Historian denies nystagmus					
Reye26	Historian denies photophobia					
Reye27	Historian denies rubbing					
Reye28	Historian denies squinting					
Reye29	Historian denies strabismus					
Reye30	Historian denies tearing					
Reye31	Historian denies vision changes					
Reye32	Historian reports eye discharge					
Reye33	Historian reports eye pain					
Reye34	Historian reports eye redness					
Reye35	Historian reports itching					
Reye36	Historian reports nystagmus					
Reye37	Historian reports photophobia					
Reye38	Historian reports rubbing					
Reye39	Historian reports squinting					
Reye40	Historian reports strabismus					
Reye41	Historian reports tearing					
Reye42	Historian reports vision changes					
Reye43	Patient does not wear glasses					
Reye44	Patient wears glasses					
Rgi147	Historian denies abdominal cramping					
Rgi148	Historian denies abdominal pain					
Rgi149	Historian denies anorexia					
Rgi150	Historian denies appetite changes					
Rgi151	Historian denies constipation					
Rgi152	Historian denies diarrhea					
Rgi153	Historian denies encopresis					
Rgi154	Historian denies feeding difficulties					
Rgi155	Historian denies flatulence					
Rgi156	Historian denies food intolerance					
Rgi157	Historian denies formula intolerance					
Rgi158	Historian denies hematemesis					
Rgi159	Historian denies hematochezia					
Rgi160	Historian denies jaundice					
Rgi161	Historian denies melena					
Rgi162	Historian denies nausea					
Rgi163	Historian denies pica					
Rgi164	Historian denies stool changes					
Rgi165	Historian denies vomiting					
Rgi166	Historian reports abdominal cramping					
Rgi167	Historian reports abdominal pain					
Rgi168	Historian reports anorexia					
Rgi169	Historian reports appetite changes					
Rgi170	Historian reports constipation					
Rgi171	Historian reports diarrhea					
Rgi172	Historian reports encopresis					
Rgi173	Historian reports feeding difficulties					
Rgi174	Historian reports flatulence					
Rgi175	Historian reports food intolerance					
Rgi176	Historian reports formula intolerance					
Rgi177	Historian reports hematemesis					
Rgi178	Historian reports hematochezia					
Rgi179	Historian reports jaundice					
Rgi180	Historian reports melena					
Rgi181	Historian reports nausea					
Rgi182	Historian reports pica					
Rgi183	Historian reports stool changes					
Rgi184	Historian reports vomiting					
Rgu185	Historian denies bladder habit changes					
Rgu186	Historian denies changes in urinary stream					
Rgu187	Historian denies dysuria					
Rgu188	Historian denies enuresis					
Rgu189	Historian denies foul smelling urine					
Rgu190	Historian denies frequency					
Rgu191	Historian denies genital itching					
Rgu192	Historian denies hematuria					
Rgu193	Historian denies hesitancy					
Rgu194	Historian denies hot flashes					
Rgu195	Historian denies impotence					
Rgu196	Historian denies incontinence					
Rgu197	Historian denies menorrhagia					
Rgu198	Historian denies penile discharge					
Rgu199	Historian denies polyuria					
Rgu200	Historian denies pregnancy					
Rgu201	Historian denies sexual activity					
Rgu202	Historian denies urinary frequency					
Rgu203	Historian denies urinary retention					
Rgu204	Historian denies urinary urgency					
Rgu205	Historian denies urine output changes					
Rgu207	Historian denies vaginal bleeding					
Rgu208	Historian denies vaginal discharge					
Rgu209	Historian denies vaginal itching					
Rgu210	Historian reports bladder habit changes					
Rgu211	Historian reports changes in urinary stream					
Rgu212	Historian reports dysuria					
Rgu213	Historian reports enuresis					
Rgu214	Historian reports foul smelling urine					
Rgu216	Historian reports genital itching					
Rgu217	Historian reports hematuria					
Rgu218	Historian reports hesitancy					
Rgu219	Historian reports hot flashes					
Rgu220	Historian reports impotence					
Rgu221	Historian reports incontinence					
Rgu222	Historian reports menorrhagia					
Rgu223	Historian reports metrorrhagia					
Rgu224	Historian reports penile discharge					
Rgu225	Historian reports polyuria					
Rgu226	Historian reports pregnancy					
Rgu227	Historian reports sexual activity					
Rgu228	Historian reports urinary frequency					
Rgu229	Historian reports urinary retention					
Rgu230	Historian reports urinary urgency					
Rgu231	Historian reports urine output changes					
Rgu232	Historian reports vaginal bleeding					
Rgu233	Historian reports vaginal discharge					
Rgu234	Historian reports vaginal itching					
Rhemo357	Historian denies abnormal blood clotting					
Rhemo358	Historian denies adenopathy					
Rhemo359	Historian denies anemia					
Rhemo360	Historian denies easy bruising					
Rhemo361	Historian denies gum bleeding					
Rhemo362	Historian denies petechiae					
Rhemo363	Historian reports abnormal blood clotting					
Rhemo364	Historian reports adenopathy					
Rhemo365	Historian reports anemia					
Rhemo366	Historian reports easy bruising					
Rhemo367	Historian reports gum bleeding					
Rhemo368	Historian reports petechiae					
Rmusk235	Historian denies arthralgias					
Rmusk236	Historian denies back pain					
Rmusk237	Historian denies bony pain					
Rmusk238	Historian denies deformity					
Rmusk239	Historian denies fall					
Rmusk240	Historian denies gait changes					
Rmusk241	Historian denies injury					
Rmusk242	Historian denies joint pain					
Rmusk243	Historian denies joint redness					
Rmusk244	Historian denies joint stiffness					
Rmusk245	Historian denies joint swelling					
Rmusk246	Historian denies limp					
Rmusk247	Historian denies muscle pain					
Rmusk248	Historian denies myalgias					
Rmusk249	Historian denies neck pain					
Rmusk250	Historian denies posture changes					
Rmusk251	Historian denies spasms					
Rmusk252	Historian denies tics					
Rmusk254	Historian reports arthralgias					
Rmusk255	Historian reports back pain					
Rmusk256	Historian reports bony pain					
Rmusk257	Historian reports deformity					
Rmusk258	Historian reports fall					
Rmusk259	Historian reports gait changes					
Rmusk260	Historian reports injury					
Rmusk261	Historian reports joint pain					
Rmusk262	Historian reports joint redness					
Rmusk263	Historian reports joint stiffness					
Rmusk264	Historian reports joint swelling					
Rmusk265	Historian reports limp					
Rmusk266	Historian reports muscle pain					
Rmusk267	Historian reports myalgias					
Rmusk268	Historian reports neck pain					
Rmusk269	Historian reports posture changes					
Rmusk270	Historian reports spasms					
Rmusk271	Historian reports tics					
Rneuro293	Historian denies confusion					
Rneuro294	Historian denies coordination difficulties					
Rneuro295	Historian denies dizziness					
Rneuro296	Historian denies focal weakness					
Rneuro297	Historian denies gait changes					
Rneuro298	Historian denies headache					
Rneuro299	Historian denies hyperactivity					
Rneuro300	Historian denies irritability					
Rneuro301	Historian denies lethargy					
Rneuro302	Historian denies mental status changes					
Rneuro303	Historian denies paralysis					
Rneuro304	Historian denies paresthesias					
Rneuro305	Historian denies seizures					
Rneuro306	Historian denies sensory changes					
Rneuro307	Historian denies speech changes					
Rneuro309	Historian denies tics					
Rneuro310	Historian denies tingling					
Rneuro311	Historian denies tremors					
Rneuro312	Historian denies unusual movements					
Rneuro313	Historian denies vertigo					
Rneuro315	Historian reports confusion					
Rneuro316	Historian reports coordination difficulties					
Rneuro317	Historian reports dizziness					
Rneuro318	Historian reports focal weakness					
Rneuro319	Historian reports gait changes					
Rneuro320	Historian reports headache					
Rneuro321	Historian reports hyperactivity					
Rneuro322	Historian reports irritability					
Rneuro323	Historian reports lethargy					
Rneuro324	Historian reports mental status changes					
Rneuro325	Historian reports paralysis					
Rneuro326	Historian reports paresthesias					
Rneuro327	Historian reports seizures					
Rneuro328	Historian reports sensory changes					
Rneuro329	Historian reports speech changes					
Rneuro331	Historian reports tics					
Rneuro332	Historian reports tingling					
Rneuro333	Historian reports tremors					
Rneuro334	Historian reports unusual movements					
Rneuro335	Historian reports vertigo					
Rneuro336	Historian reports weakness					
RNP1	Advance Directives- Custodian of the Document					
RNP10	Advance Directives-CPR - do not perform					
RNP100	Blood product -leukocyte reduced PRBC type: AB negative					
RNP101	Blood product -leukocyte reduced PRBC type: O positive					
RNP102	Blood product -leukocyte reduced PRBC type: O negative					
RNP103	Blood product -platelets Unit number					
RNP104	Blood product -platelets Expiration date					
RNP105	Blood product -platelets type: A positive					
RNP106	Blood product -platelets type: A negative					
RNP107	Blood product -platelets type: B positive					
RNP108	Blood product -platelets type: B negative					
RNP109	Blood product -platelets type: AB positive					
RNP11	Advance Directives-Intubation - perform					
RNP110	Blood product -platelets type: AB negative					
RNP111	Blood product -platelets type: O positive					
RNP112	Blood product -platelets type: O negative					
RNP113	Blood product - FFP Unit number					
RNP114	Blood product - FFP Expiration date					
RNP115	Blood product - FFP type: A positive					
RNP116	Blood product - FFP type: A negative					
RNP117	Blood product - FFP type: B positive					
RNP118	Blood product - FFP type: B negative					
RNP119	Blood product - FFP type: AB positive					
RNP12	Advance Directives-Intubation - Do not perform					
RNP120	Blood product - FFP type: AB negative					
RNP121	Blood product - FFP type: O positive					
RNP122	Blood product - FFP type: O negative					
RNP123	first unit given					
RNP124	second unit given					
RNP125	third unit given					
RNP126	fourth unit given					
RNP127	fifth unit given					
RNP128	sixth unit given					
RNP129	Blood Transfusion stopped at					
RNP13	Advance Directives-IVF and support measures - Perform					
RNP130	Whole blood transfusion completed					
RNP131	Whole blood transfusion completed Unit number					
RNP132	Whole blood transfusion completed Amount infused (mL)					
RNP133	PRBC transfusion completed					
RNP134	PRBC transfusion completed Unit number					
RNP135	PRBC transfusion completed Amount infused (mL)					
RNP136	Leukocyte reduced PRBC transfusion completed					
RNP137	Leukocyte reduced PRBC transfusion completed Unit number					
RNP138	Leukocyte reduced PRBC transfusion completed Amount infused (mL)					
RNP139	Platelet transfusion completed					
RNP14	Advance Directives-IVF and support measures - Do not Perform					
RNP140	Platelet transfusion completed Unit number					
RNP141	Platelet transfusion completed Amount infused (mL)					
RNP142	FFP transfusion completed					
RNP143	FFP transfusion completed Unit number					
RNP144	FFP transfusion completed Amount infused (mL)					
RNP145	transition record given to patient 					
RNP146	Patient requested an electronic copy of Discharge Instruction					
RNP147	Patient provided an electronic copy of Discharge Instruction					
RNP148               	Patient left ED on (date)  					
RNP149              	Patietn left ED at (time) 					
RNP15	Advance Directives-Antibiotics - Perform					
RNP150	discharge instructions given to					
RNP151	Simple/moderate discharge teaching performed					
RNP152	complex discharge teaching performed					
RNP16	Advance Directives-Antibiotics - Do not Perform					
RNP17	Advance Directives-Other 					
RNP18	Intake total					
RNP19	Output total					
RNP2	Advance Directives-Effective Date					
RNP20	PreOp-NPO Since					
RNP21	PreOp-Procedure/MD with Pat					
RNP22	PreOp-Procedure/MD with Parnt					
RNP23	PreOp-VProcedure/MD with Guard					
RNP24	PreOp-Procedure/MD with Othr					
RNP25	PreOp-SBE Prophylaxis No					
RNP26	PreOp-SBE ProphylaxisYes					
RNP27	PreOp-SBE Prophylaxis Oth					
RNP28	PreOp Implanted CardiacDevNo					
RNP29	PreOp- Implanted CardiacDevAICD					
RNP3	Advance Directives-Full code - no advance directives					
RNP30	PreOp-Implanted CardiacDev Pacer					
RNP31	PreOp-Implanted CardiacDev AICD-PM					
RNP32	PreOp-Implanted CardiacDev Oth					
RNP33	PreOp-SleepApnea No					
RNP34	PreOp-SleepApnea Yes					
RNP35	PreOp-SleepApnea Oth					
RNP36	PreOp-Verify ID Band On Yes					
RNP37	PreOp-Verify ID Band On Othr					
RNP38	PreOp-AllergyReviewd Yes					
RNP39	PreOp-AllergyReviewd Oth					
RNP4	Advance Directives-Power of attorney					
RNP40	PreOp-AllergyBandOn Yes					
RNP41	PreOp-AllergyBandOn Oth					
RNP42	PreOp-CautionBand No					
RNP43	PreOp-CautionBand Yes					
RNP44	PreOp-CautionBand Oth					
RNP45	PreOp-Glasses or Contacts Sent No					
RNP46	PreOp-Glasses or Contacts SenttYes					
RNP47	PreOp-Glasses or Contacts SentOth					
RNP48	PreOp-Hear Aid SentNo					
RNP49	PreOp-Hear Aid SentYes					
RNP5	Advance Directives-living will					
RNP50	PreOp-Hear Aid SentOth					
RNP51	PreOp-Dentures/PartialSent No					
RNP52	PreOp-Dentures/PartialSent Yes					
RNP53	PreOp-Dentures/PartialSent Oth					
RNP54	PreOp-JewlryOff Yes					
RNP55	PreOp-JewlryOff Ref					
RNP56	PreOp-JewlryOff Unable					
RNP57	PreOp-JewlryOff Oth					
RNP58	PreOp-HairPiece Pin Off Yes					
RNP59	PreOp-HairPiece Pin Off No					
RNP594	No functional impairment					
RNP595	uses cane/ walking stick					
RNP596	uses walker					
RNP597	uses wheel chair					
RNP598	Memory impairment					
RNP599	No memory impairment					
RNP6	Advance Directives-Unknown  - advance directives					
RNP60	PreOp Pt Equipment Sent None					
RNP600	Not aware of self, time, place, and situation					
RNP601	Not able to immediately recall a word list 					
RNP602	Not able to accurate put names to objects					
RNP603	Not able to concentrate and focus					
RNP604	Not able to determine how objects are similar to one another					
RNP605	Not able to understand and express speech					
RNP606	Not able to understand visual processes and relationships					
RNP607	Not able to recall previously presented words after a time delay					
RNP608	Not able to immediately recall elements of a story 					
RNP609	Not able  to recall previously presented pictures					
RNP61	PreOp-Pt Equipment Sent CPAP					
RNP610	Not able to recall elements of a previously presented story after a time delay					
RNP611	Not able to recall previously presented story elements after cueing					
RNP62	PreOp Pt Equipment Sent PtMeds					
RNP627	patient is unresponsive or intubuted - yes					
RNP628	patient is unresponsive or intubuted - no					
RNP629	patient passed beside swallow screen					
RNP63	PreOp-Pt Equipment Sent Prothesis					
RNP630	patient made NPO  					
RNP64	PreOp-Other Alerts					
RNP65	Above person(s) verbalized understanding of discharge instructions and follow-up care					
RNP67	Indications for blood transfusion Low hemoglobin					
RNP68	Indications for blood transfusion GI bleed					
RNP69	Indications for blood transfusion Multiple trauma					
RNP7	Advance Directives-Full code -					
RNP70	Indications for blood transfusionOther indication					
RNP71	Blood transfusion started at 					
RNP72	Blood product - whole blood  Unit number					
RNP73	Blood product - whole blood  Expiration date					
RNP74	Blood product - whole blood  type: A positive					
RNP75	Blood product - whole blood  type: A negative					
RNP76	Blood product - whole blood  type: B positive					
RNP77	Blood product - whole blood  type: B negative					
RNP78	Blood product - whole blood type: AB positive					
RNP79	Blood product - whole blood  type: AB negative					
RNP8	Advance Directives-Full DNR					
RNP80	Blood product - whole blood type: O positive					
RNP81	Blood product - whole blood  type: O negative					
RNP82	Blood band number					
RNP83	Blood product -PRBC Unit number					
RNP84	Blood product -PRBC Expiration date					
RNP85	Blood product -PRBC type: A positive					
RNP86	Blood product -PRBC type: A negative					
RNP87	Blood product -PRBC type: B positive					
RNP88	Blood product -PRBC type: B negative					
RNP89	Blood product -PRBC type: AB positive					
RNP9	Advance Directives-CPR - perform 					
RNP90	Blood product -PRBC type: AB negative					
RNP91	Blood product -PRBC  type: O positive					
RNP92	Blood product -PRBC  type: O negative					
RNP93	Blood product -leukocyte reduced PRBC Unit number					
RNP94	Blood product -leukocyte reduced PRBC Expiration date					
RNP95	Blood product -leukocyte reduced PRBC type: A positive					
RNP96	Blood product -leukocyte reduced PRBC type: A negative					
RNP97	Blood product -leukocyte reduced PRBC type: B positive					
RNP98	Blood product -leukocyte reduced PRBC type: B negative					
RNP99	Blood product -leukocyte reduced PRBC type: AB positive					
Rpsych383	Historian denies alcohol abuse					
Rpsych384	Historian denies anxiety					
Rpsych385	Historian denies depression					
Rpsych386	Historian denies drug abuse					
Rpsych387	Historian denies emotional lability					
Rpsych388	Historian denies hallucinations					
Rpsych389	Historian denies homicidal ideation					
Rpsych390	Historian denies memory loss					
Rpsych391	Historian denies mood changes					
Rpsych392	Historian denies night terrors					
Rpsych393	Historian denies phobias					
Rpsych394	Historian denies school difficulties					
Rpsych395	Historian denies suicidal ideation					
Rpsych396	Historian denies tantrums					
Rpsych397	Historian denies temperament changes					
Rpsych398	Historian reports alcohol abuse					
Rpsych399	Historian reports anxiety					
Rpsych400	Historian reports depression					
Rpsych401	Historian reports drug abuse					
Rpsych402	Historian reports emotional lability					
Rpsych403	Historian reports hallucinations					
Rpsych404	Historian reports homicidal ideation					
Rpsych405	Historian reports memory loss					
Rpsych406	Historian reports mood changes					
Rpsych407	Historian reports night terrors					
Rpsych408	Historian reports phobias					
Rpsych409	Historian reports school difficulties					
Rpsych410	Historian reports suicidal ideation					
Rpsych411	Historian reports tantrums					
Rpsych412	Historian reports temperament changes					
Rresp120	Historian denies apnea					
Rresp121	Historian denies central cyanosis					
Rresp122	Historian denies cough					
Rresp123	Historian denies cyanosis					
Rresp124	Historian denies exercise intolerance					
Rresp125	Historian denies peripheral cyanosis					
Rresp126	Historian denies shortness of breath					
Rresp127	Historian denies sputum					
Rresp128	Historian denies stridor					
Rresp129	Historian denies wheezing					
Rresp130	Historian reports apnea					
Rresp131	Historian reports central cyanosis					
Rresp132	Historian reports cough					
Rresp133	Historian reports cyanosis					
Rresp134	Historian reports exercise intolerance					
Rresp135	Historian reports peripheral cyanosis					
Rresp136	Historian reports shortness of breath					
Rresp137	Historian reports sputum					
Rresp138	Historian reports stridor					
Rresp139	Historian reports wheezing					
Rresp140	sputum described as clear					
Rresp141	sputum described as gray					
Rresp142	sputum described as green					
Rresp143	sputum described as pink tinged					
Rresp144	sputum described as thick					
Rresp145	sputum described as thin					
Rresp146	sputum described as yellow					
Rskin273	Historian denies cellulitis					
Rskin274	Historian denies decubiti					
Rskin275	Historian denies hair changes					
Rskin276	Historian denies induration					
Rskin277	Historian denies nail changes					
Rskin278	Historian denies pigmentation changes					
Rskin279	Historian denies pruritis					
Rskin280	Historian denies rash					
Rskin281	Historian denies skin changes					
Rskin282	Historian denies skin lesions					
Rskin283	Historian reports cellulitis					
Rskin284	Historian reports decubiti					
Rskin285	Historian reports hair changes					
Rskin286	Historian reports induration					
Rskin287	Historian reports nail changes					
Rskin288	Historian reports pigmentation changes					
Rskin289	Historian reports pruritis					
Rskin290	Historian reports rash					
Rskin291	Historian reports skin changes					
Rskin292	Historian reports skin lesions					
SH1	PMHX surgical history notes - free text box					
SH10	PSHx: colostomy					
SH11	PSHx: cesarean section					
SH12	PSHx: craniotomy					
SH13	PSHx: dialysis shunt					
SH14	PSHx: feeding tube placement					
SH15	PSHx: gastric bypass					
SH16	PSHx: hernia repair					
SH17	PSHx: hysterectomy					
SH18	PSHx: ileostomy					
SH19	PSHx: laparotomy					
SH2	PSHx: amputation to left upper extremity					
SH20	PSHx: mastectomy to left breast					
SH21	PSHx: mastectomy to right breast					
SH22	PSHx: mastectomy to both breast					
SH23	PSHx: left nephrectomy					
SH24	PSHx: right nephrectomy					
SH25	PSHx:  left oophorectomy					
SH26	PSHx:  right oophorectomy					
SH27	PSHx: bilateral oophorectomy					
SH28	PSHx: orthopedic surgery					
SH29	PSHx: prostatectomy					
SH3	PSHx: amputation to right upper extremity					
SH30	PSHx: splenectomy					
SH31	PSHx: spinal surgery - cervical					
SH32	PSHx: spinal surgery - thoracic					
SH33	PSHx: spinal surgery - lumbar					
SH34	PSHx: spinal surgery - sacral					
SH35	PSHx: thoracotomy					
SH36	PSHx: thyroidectomy					
SH37	PSHx: tonsillectomy					
SH38	PSHx: transplant - corneal					
SH39	PSHx: transplant - heart					
SH4	PSHx: amputation to left lower extremity					
SH40	PSHx: transplant - kidney					
SH41	PSHx: transplant - liver					
SH42	PSHx: transplant - lung					
SH43	PSHx: transplant - pancreas					
SH44	PSHx: tubal ligation					
SH45	PSHx: valve replacement - aortic with artificial valve					
SH46	PSHx: valve replacement - aortic with tissue valve					
SH47	PSHx: valve replacement - mitral with artificial valve					
SH48	PSHx: valve replacement - mitral with tissue valve					
SH49	PSHx: valve replacement - tricuspid with artificial valve					
SH5	PSHx: amputation to right lower extremity					
SH50	PSHx: valve replacement - tricuspid with tissue valve					
SH51	PSHx: valve replacement - pulmonary with artificial valve					
SH52	PSHx: valve replacement -pulmonary with tissue valve					
SH53	PSHx: vasectomy					
SH54	PSHx:  adenoidectomy					
SH55	PSHx:  congenital heart defect repair					
SH56	PSHx:  myringotomy tubes					
SH57	PSHx:  percutaneous nephrostomy					
SH58	PSHx:  pyloroplasty					
SH59	PSHx:  ventriculoperitoneal shunt					
SH6	PSHx: appendectomy					
SH60	PSHx:  circumcision					
SH61	PSHx:  ureto-vesicular reimplantation					
SH62	PSHx:   amputation  LUE above the elbow					
SH63	PSHx:   amputation  LUE below the elbow					
SH64	PSHx:   amputation  RUE above the elbow					
SH65	PSHx:   amputation  RUE below the elbow					
SH66	PSHx:   amputation  LLE above the elbow					
SH67	PSHx:   amputation  LLE below the elbow					
SH68	PSHx:   amputation  RLE above the elbow					
SH69	PSHx:    amputation RLE below the elbow					
SH7	PSHx: carpal tunnel surgery					
SH70	PSHx:   amputation  BI-LAT above the elbow					
SH71	PSHx:    amputation BI-LAT below the elbow					
SH72	PSHx:  amputation other					
SH73	PSHx:   amputation  LLE above the knee					
SH74	PSHx:   amputation  LLE below the knee					
SH75	PSHx:   amputation  RLE above the knee					
SH76	PSHx:    amputation RLE below the knee					
SH77	PSHx:   amputation  BI-LAT above the knee					
SH78	PSHx:    amputation BI-LAT below the knee					
SH8	PSHx: coronary artery bypass graft surgery					
SH9	PSHx: cholecystectomy					
SMKSTAT2.1	Current daily smoker					
SMKSTAT2.2	Occasional smoker - Current some day smoker					
SMKSTAT2.3	Former smoker					
SMKSTAT2.4	Denies smoking					
SMKSTAT2.5	Unknown, if patient is a current smoker.					
SMKSTAT2.9	Unknown, if patient has ever smoked					
smoker-0	current smoker					
SYesStrangled	Physical Abuse -Strangled					
T1	LMP					
T20	Vaccinations/ immunizations up to date					
T21	Vaccinations./ immunizations not to up to date					
T24	Tetanus NUTD					
T25	Tetanus UTD					
T28	Injury Incident Date					
T29	Injury Incident Time					
T30	Transferred from outside facility(other acute care facility) name					
T31	Work Related -  Yes					
T32	Work Related - No					
T33	Incident City					
T34	Incident State					
T35	Lactating Yes					
T36	Lactating No					
T37	Halton ambulance - date					
T38	Halton ambulance- time					
T39	Metro ambulance- date 					
T40	Metro ambulance - time					
T41	Peel ambulance - date					
T42	Peel ambulance - time					
T43	York ambulance- date					
T44	York ambulance- time 					
T45	Patient confirms pregnancy					
T46	Patient pregnant via urine					
T47	Patient pregnancy test yes awaiting results					
T48	Infectious disease - c-diff					
T49	Infectious disease - leukopenic precautions					
T50	Infectious disease - MRSA 					
T51	Infectious disease -  not known					
T52	Infectious disease - TB tuberculosis - treated					
T53	Infectious disease - VRE					
T54	Patient pregnant - No					
T55	Patient pregnant - No via urine					
T56	Patient pregnant - IUP via US					
T57	Patient pregnant - Unknown					
T58	Gestational age - < 6 weeks by history					
T59	Gestational age - 6 - 9 weeks by history					
T60	Gestational age - 9 - 12 weeks by history					
T61	Gestational age - 12 - 18 weeks by history					
T62	Gestational age - second trimester					
T63	Gestational age - third trimester					
T64	Triage, Nutrition Screening Birth Wt <2 Kg					
T65	Triage, Nutrition Screening Birth<32Wk Gestation					
T66	Triage, Nutrition Screening Teen Pregnancy					
T67	Triage, Nutrition Screening Pregnant w/Diabetes					
T68	Triage, Nutrition Screening PG w/MultipleFetuses					
T69	Triage, Nutrition Screening PG w/HyperemesisGrav					
T70	Triage, Nutrition Screening NutritionScrn Result					
T71	Triage, Unable to Complete Screening - UTA Nutrition					
T72	Triage, Abuse/Neglect Screening Abuse/Neglect Screen					
T73	Triage, Abuse/Neglect Screening  Abuse/Neglect Type					
T74	Triage, Abuse/Neglect Screening AbuseNeglectFollowup					
T75	Triage, Abuse/Neglect Screening  MD/Provider Notified					
T76	Triage, Unable to Complete Screening UTA Abuse/Neglect					
T77	Triage, Cultural Practice Screening Cultural Practice					
T78	Total FLACC Score					
T79	Pain #1 Location					
T80	Numeric Pain Scale#1					
T81	Faces Pain Scale #1					
T82	Total NIPS Score					
T83	Nonverbal Pain Signs					
T84	Pain #2 Location					
T85	Numeric Pain Scale#2					
T86	BMI Total score 					
T87	Suicide Risk  - yes					
T88	suspicion of domestic violence					
T89	Suicide Risk- no					
T90	Suspected abuse/neglect   - no					
T91	no suspicion of domestic violence 					
T92	Accident date					
T93	presenting problem					
T94	estimated height					
R425	Historian reports lightheadedness					
R426	Historian denies  lightheadedness					
T95	Ambulance run sheet number					
T96	Pregnancy - Unable to access					
T97	Breast feeding  - yes					
T98	breast feeding  - no					
T99	breast feeding - possible					
T100	breast feeding - unable to access					
T101	pregnancy -  possible					
RNP153	beside verification of blood complete with 2 RN check					
RNP154	Blood transfusion co-sign RN name					
T102	Patient visual assessment at					
A75	patient arrived at  (template docuemantion) 					
RNP155	Infection Alert					
RNP156	Procedure as stated by patient					
RNP157	Surgeon					
RNP158	Procedure/Side/Site verified with patient and consent? No 					
RNP159	Procedure/Side/Site verified with patient and consent? NA 					
RNP160	Procedure/Side/Site verified with patient and consent? Yes 					
RNP161	Surgical site marked? No					
RNP162	Surgical site marked? NA 					
RNP163	Surgical site marked? Yes 					
RNP164	Site marked Comment					
RNP165	Date of surgery					
RNP166	Time of surgery					
RNP167	Patient''s preferred name					
RNP168	Person Waiting					
RNP169	Person Waiting Relationship - daughter					
RNP170	Person Waiting Relationship - Father					
RNP171	Person Waiting Relationship - Friend					
RNP172	Person Waiting Relationship - Husband					
RNP173	Person Waiting Relationship - Mother					
RNP174	Person Waiting Relationship - Other					
RNP175	Person Waiting Relationship - Son					
RNP176	Person Waiting Relationship - Significant other					
RNP177	Person Waiting Relationship - Spouse					
RNP178	Person Waiting Relationship - Wife					
RNP179	Phone #					
RNP180	Cell #					
RNP181	NPO Yes 					
RNP182	NPO No 					
RNP183	Last Solid Intake: Date					
RNP184	Last Solid Intake: Time					
RNP185	Last Liquid Intake: Date					
RNP186	Last Liquid Intake: Time					
RNP187	Vital signs Comments					
RNP188	Pre-Op Teaching completed? Yes 					
RNP189	Pre-Op Teaching completed? No					
RNP190	Pre-op Nurse''s Remarks					
RNP191	EKG on chart? No 					
RNP192	EKG on chart? NA					
RNP193	EKG on chart? Yes					
RNP194	Pre-op EKG remarks 					
RNP195	Lab Blood Results on Chart? NO					
RNP196	Lab Blood Results on Chart? NA					
RNP197	Lab Blood Results on Chart? Yes					
RNP198	X-Ray Reports on Chart? No					
RNP199	X-Ray Reports on Chart? NA					
RNP200	X-Ray Reports on Chart? Yes					
RNP201	Pre -op x-ray remarks 					
RNP202	History & Physical on Chart?  No					
RNP203	History & Physical on Chart?  NA 					
RNP204	History & Physical on Chart?  Yes 					
RNP205	pre- op History and physical remarks 					
RNP206	Pre-Op Surgeon''s Note on Chart? No 					
RNP207	Pre-Op Surgeon''s Note on Chart? NA 					
RNP208	Pre-Op Surgeon''s Note on Chart? YES					
RNP209	Pre-op surgeons remarks					
RNP210	OP Consent Signed & on Chart? No 					
RNP211	OP Consent Signed & on Chart? NA 					
RNP212	OP Consent Signed & on Chart? Yes					
RNP213	Special Consent Signed- on Chart? No 					
RNP214	Special Consent Signed- on Chart? NA					
RNP215	Special Consent Signed- on Chart? Yes					
RNP216	Identification Bracelet on? No					
RNP217	Identification Bracelet on?  NA					
RNP218	Allergy Band on? No					
RNP219	Allergy Band on? NA					
RNP220	Transfusion Band on? No 					
RNP221	Transfusion Band on? Na 					
RNP222	Transfusion Band on? Yes 					
RNP223	Loose Teeth? No 					
RNP224	Loose Teeth? Na 					
RNP225	Loose Teeth? Yes 					
RNP226	Dentures Removed? No 					
RNP227	Dentures Removed? Na 					
RNP228	Dentures Removed? Yes 					
RNP229	dentures  - bedside					
RNP230	dentures - sent home					
RNP231	dentures - lock box					
RNP232	dentures - with family 					
RNP233	dentures - with patient 					
RNP234	Prosthesis Removed?					
RNP235	Prosthesis Removed?					
RNP236	Prosthesis Removed?					
RNP237	Prosthesis - bedside					
RNP238	Prosthesis - sent home					
RNP239	Prosthesis -  lock box					
RNP240	Prosthesis - with family					
RNP241	Prosthesis - with patient					
RNP242	Glasses Removed? No					
RNP243	Glasses Removed? NA 					
RNP244	Glasses Removed? Yes					
RNP245	glasses - bedside					
RNP246	glasses - sent home					
RNP247	glasses - lock box					
RNP248	glasses - with family					
RNP249	glasses - with patient					
RNP250	Contact Lenses Out? No					
RNP251	Contact Lenses Out? NA 					
RNP252	Contact Lenses Out? Yes					
RNP253	Contact lenses - bedside					
RNP254	Contact lenses - sent home					
RNP255	Contact lenses - lock box					
RNP256	Contact lenses - with family 					
RNP257	Contact lenses - with patient					
RNP258	All Jewelry Removed? No					
RNP259	All Jewelry Removed? NA					
RNP260	Jewelry - bedside					
RNP261	Jewelry - sent home					
RNP262	Jewelry - lock box					
RNP263	Jewelry - with family					
RNP264	Jewelry - with patient					
RNP265	Hearing Aids Removed? No 					
RNP266	Hearing Aids Removed? NA					
RNP267	Hearing Aids Removed? Yes					
RNP268	Hearing aids - bedside					
RNP269	Hearing aids - sent home					
RNP270	Hearing aids - lock box					
RNP271	Hearing aids - with family					
RNP272	Hearing aids - with patient					
RNP273	Make-up Removed? No 					
RNP274	Make-up Removed?   Na 					
RNP275	Make-up Removed?  Yes 					
RNP276	Hospital Gown On? No 					
RNP277	Hospital Gown On? Na					
RNP278	Hospital Gown On? Yes 					
RNP279	Voided Prior to Surgery? No 					
RNP280	Voided Prior to Surgery? Na 					
RNP281	Voided Prior to Surgery? Yes 					
RNP282	Side Rails Up? No 					
RNP283	Side Rails Up? Na 					
RNP284	Side Rails Up? Yes 					
RNP285	Type of TED Hose - bilateral calf					
RNP286	Type of TED Hose - bilateral thigh					
RNP287	Type of TED Hose - left calf 					
RNP288	Type of TED Hose - left thigh					
RNP289	Type of TED Hose -  non-operative leg 					
RNP290	Type of TED Hose - right calf 					
RNP291	Type of TED Hose -  right thigh					
RNP292	Type of SCD - bilateral calf					
RNP293	Type of SCD - bilateral foot 					
RNP294	Type of SCD - bilateral thigh					
RNP295	Type of SCD - left calf 					
RNP296	Type of SCD - left foot 					
RNP297	Type of SCD - left thigh					
RNP298	Type of SCD - non operative leg					
RNP299	Type of SCD - right calf 					
RNP300	Type of SCD - right foot 					
RNP301	Type of SCD - right thigh					
RNP302	Pt. on Beta blocker at home?  No					
RNP303	Pt. on Beta blocker at home? Na 					
RNP304	Pt. on Beta blocker at home?  Yes 					
RNP305	Last Dose Taken Date					
RNP306	Last Dose Taken time 					
RNP307	Surgical site clipped? No 					
RNP308	Surgical site clipped?  Na 					
RNP309	Surgical site clipped? Yes 					
RNP310	Skin Prep - day of surgery skin prep 					
RNP311	Skin Prep - home skin prep 					
RNP312	Skin Prep - none required 					
RNP313	Pre-op Notes					
A76	GCS Eye opening: (4) - Spontaneous					
A77	GCS Eye opening: (3) To speech					
A78	GCS Eye opening: (2) - To pain					
A79	GCS Eye opening: (1) - Absent					
A80	GCS Verbal: (5) - Oriented/conversive					
A81	GCS Verbal: (4) - Confused/disoriented					
A82	GCS Verbal: (3) - Inappropriate words					
A83	GCS Verbal: (2) - Incomprehensible sounds					
A84	GCS Verbal: (1) - Absent					
A85	GCS under 1 Verbal: (5) - Smile and coos appropriately					
A86	GCS under 1 Verbal: (4) - Cries and is consolable					
A87	GCS under 1 Verbal: (3) - Persistent, inappropriate crying and/or screaming					
A88	GCS under 1 Verbal: (2) - Grunts, agitated, and restless					
A89	GCS under 1 Verbal: (1) - Absent					
A90	GCS 1-2yr Verbal: (5) -Babbles, Coos appropriately					
A91	GCS 1-2yr  Verbal: (4) - Cries but is consolable					
A92	GCS 1-2yr Verbal: (3) - Persistent crying to pain					
A93	GCS 1-2yr Verbal: (2) - Grunts/Moans to pain					
A94	GCS 1-2yr Verbal: (1) - Absent					
A95	GCS 2-5yr Verbal: (5) - Appropriate words/phrases					
A96	GCS 2-5yr Verbal: (4) - Inappropriate words					
A97	GCS 2-5yr Verbal: (3) - Persistent cries and screams					
A98	GCS 2-5yr Verbal: (2) - Grunts					
A99	GCS 2-5yr Verbal: (1) - Absent					
A100	GCS Motor: (6) - Obeys commands/Spontaneous					
A101	GCS Motor: (5) - Localizes Pain					
A102	GCS Motor: (4) - Withdraws to Pain					
A103	GCS Motor: (3) - Abnormal Flexion to Pain					
A104	GCS Motor: (2) - Abnormal Extension to Pain					
A105	GCS Motor: (1) - Absent					
A106	GCS Total:					
RNP314	Braden scale (1) Sensory perception completely limited					
RNP315	Braden scale (2) Sensory perception very limited					
RNP316	Braden scale (3) Sensory perception slightly limited					
RNP317	Braden scale (4) Sensory perception has no impairment					
RNP318	Braden scale (1) Skin is constantly moist					
RNP319	Braden scale (2) Skin is very moist					
RNP320	Braden scale (3) Skin is occasionally moist					
RNP321	Braden scale (4) Skin is rarely moist					
RNP322	Braden scale activity(1) Patient is bedfast					
RNP323	Braden scale activity(2) Patient is chairfast					
RNP324	Braden scale activity(3) Patient walks occasionally					
RNP325	Braden scale activity(4) Patient walks frequently					
RNP326	Braden scale mobility (1) Completely immobile					
RNP327	Braden scale mobility (2) Very limited mobility					
RNP328	Braden scale mobility (3) Slightly limited mobility					
RNP329	Braden scale mobility (4) No mobility limitations					
RNP330	Braden scale nutrition (1) Very poor nutrition					
RNP331	Braden scale nutrition (2) Nutrition is probably inadequate					
RNP332	Braden scale nutrition (3) Adequate nutrition					
RNP333	Braden scale nutrition (4) Excellent Nutrition					
RNP334	Braden scale  (1) Patient has problem moving					
RNP335	Braden scale  (2) Patient has potential problem moving					
RNP336	Braden scale  (3) Patient has no apparent problem moving					
RNP337	Total  Braden scale score 					
RNP338	Braden Risk Total 19-23 No Risk					
RNP339	Braden Risk Total 15-18 Low Risk					
RNP340	Braden Risk Total 13-14 Moderate Risk					
RNP341	Braden Risk Total 10-12 High Risk					
RNP342	Braden Risk Total 9 or Below Very High Risk					
T103	LMP - unknown					
T104	LMP not applicable					
T105	LMP - Menopause					
FSH24	Drug History: Denies					
FSH25	Drug History: former					
FSH26	Drug History: current					
SH79	No surgical history					
SH80	No relevant surgical history					
SH81	surgical history Unavailable					
SH82	No previous surgical history					
SH83	Patient''s previous surgical history is not relevent to the case.					
FSH27	Former drug history  Benzodiazepines					
FSH28	Former drug history  Cocaine					
FSH29	Former drug history Heroin					
FSH30	Former drug history Inhalants					
FSH31	Former drug history Marijuana					
FSH32	Former drug history Medical Marijuana					
FSH33	Former drug history Methamphetamine					
FSH34	Former drug history Opiates					
FSH35	Former drug history Rx Medications					
FSH36	Former drug history Drug History Notes					
FSH37	Current drug history 					
FSH38	Current drug history Benzodiazepines					
FSH39	Current drug history Cocaine					
FSH40	Current drug history Heroin					
FSH41	Current drug history Inhalants					
FSH42	Current drug history Marijuana					
FSH43	Current drug history Medical Marijuana					
FSH44	Current drug history Methamphetamine					
FSH45	Current drug history Opiates					
FSH46	Current drug history Rx Medications					
FSH47	Current drug history Drug History Notes					
SH84	Feeding Tube Type - G tube					
SH85	Feeding Tube Type - J Tube					
SH86	Feeding Tube Type - Dobhoff					
SH87	Feeding Tube Type - Other					
SH88	Feeding Tube Date of surgery					
SH89	Feeding Tube Notes					
MH199	diabetes on oral meds 					
FSH48	alcohol - < 5 drinks daily					
FSH49	alcohol - socially Frequency weekly					
FSH50	alcohol - socially Frequency twice a month					
FSH51	alcohol - socially Frequency once a month 					
FSH52	alcohol - socially Frequency rarely 					
SH90	PSHx: tracheostomy					
FSH53	smokes pack per day 0.5					
FSH54	smokes pack per day 1					
FSH55	smokes pack per day 1.5					
FSH56	smokes pack per day 2					
FSH57	smokes pack per day 2.5					
FSH58	smokes pack per day 3					
MH200	Hard of hearing 					
FSH59	Maternal history of angina					
FSH60	Maternal history of cardiac arrest					
FSH61	Maternal history of coronary artery disease					
FSH62	Maternal history of cardiomyopathy					
FSH63	Maternal history of carotid plaques					
FSH64	 Maternal history of congestive heart failure					
FSH65	Maternal history of hypotension					
FSH66	Maternal history of myocardial infarction					
FSH67	Maternal history of Rheumatic heart disease					
FSH68	Maternal history of thoracoabdominal aneurysm					
FSH69	Maternal history of arrhythmia					
FSH70	Maternal history of unspecified arrhythmia					
FSH71	Maternal history of arrhythmia, atrial fibrillation					
FSH72	Maternal history of arrhythmia, premature ventricular contractions					
FSH73	Maternal history of arrhythmia, supraventricular tachycardia					
FSH74	Maternal history of arrhythmia, ventricular tachycardia					
FSH75	Maternal history of arrhythmia, Wolf-Parkinson-White					
FSH76	Maternal history of OtherMaternal history of other arrhythmia					
FSH77	Maternal history of Valvular heart disease					
FSH78	Maternal history of unspecified valvular heart disease					
FSH79	Maternal history of valvular heart disease mitral valve prolapse					
FSH80	Maternal history of valvular heart disease, mitral valve regurgitation					
FSH81	Maternal history of valvular heart disease, aortic stenosis					
FSH82	Maternal history of valvular heart disease, aortic regurgitation					
FSH83	Maternal history of valvular heart disease, tricuspid regurgitation					
FSH84	Maternal history of angioplasty					
FSH85	Maternal history of  Stent					
FSH86	Maternal history of Pacemaker					
FSH87	Maternal history of AICD					
FSH88	Maternal history of collagen vascular disease					
FSH89	Maternal history of Lupus					
FSH90	Maternal history of Discoid (cutaneous)					
FSH91	Maternal history of Discoid (systemic)					
FSH92	Maternal history of Scleroderma					
FSH93	Maternal history of Polymyositis					
FSH94	Maternal history of Dermatomyositis					
FSH95	Maternal history of connective tissue disease					
FSH96	Maternal history of Marfan''s					
FSH97	Maternal history of Ehlers Danlos					
FSH98	Maternal history of diabetes					
FSH99	Maternal history of diabetes Type I					
FSH100	Maternal history of diabetes Type II					
FSH101	Maternal history of diabetes diet controlled					
FSH102	Maternal history of diabetes on insulin					
FSH103	Maternal history of diabetes not currently on treatment					
FSH104	Maternal history of diabetes with neuropathy					
FSH105	Maternal history of diabetes noncompliant with treatment regime					
FSH106	Maternal history of diabetes hypoglycemia					
FSH107	Maternal history of blindness					
FSH108	Maternal history of cytomegalovirus retinitis					
FSH109	Maternal history of corneal abrasion					
FSH110	Maternal history of deafness					
FSH111	Maternal history of glaucoma					
FSH112	Maternal history of labyrinthitis					
FSH113	Maternal history of otitis externa					
FSH114	Maternal history of otitis media					
FSH115	Maternal history of strep pharyngitis					
FSH116	Maternal history of temporomandibular joint pain					
FSH117	Maternal history of tinnitus					
FSH118	Maternal history of tonsillitis					
FSH119	Maternal history of endocrine disease					
FSH120	Maternal history of pituitary disorder					
FSH121	Maternal history of hypothyroidism					
FSH122	Maternal history of hyperthyroidism					
FSH123	Maternal history of hypoparathyroidism					
FSH124	Maternal history of hyperparathyroidism					
FSH125	Maternal history of hypoadrenalism (Addison''s)					
FSH126	Maternal history of hyperadrenalism (Cushing''s)					
FSH127	Maternal history of pheochromocytoma					
FSH128	Maternal history of carcinoid					
FSH129	Maternal history of gastrointestinal disease					
FSH130	Maternal history of bowel obstruction					
FSH131	Maternal history of cirrhosis					
FSH132	Maternal history of diverticulosis					
FSH133	Maternal history of diverticulitis					
FSH134	Maternal history of esophageal stricture					
FSH135	Maternal history of gallstones					
FSH136	Maternal history of gastritis					
FSH137	Maternal history of hernia					
FSH138	Maternal history of hiatal hernia					
FSH139	Maternal history of upper gastrointestinal bleed					
FSH140	Maternal history of lower gastrointestinal bleed					
FSH141	Maternal history of esophageal varices					
FSH142	Maternal history of hemorrhoids					
FSH143	Maternal history of gastroesophageal reflux disease					
FSH144	Maternal history of irritable bowel syndrome					
FSH145	Maternal history of inflammatory bowel disease: Crohn''s					
FSH146	Maternal history of inflammatory bowel disease: ulcerative colitis					
FSH147	Maternal history of pancreatitis					
FSH148	Maternal history of peptic ulcer disease					
FSH149	Maternal history of volvulus					
FSH150	Maternal history of colitis					
FSH151	Maternal history of gastroparesis					
FSH152	Maternal history of malabsorption					
FSH153	Maternal history of Hepatitis A					
FSH154	Maternal history of Hepatitis B					
FSH155	Maternal history of Hepatitis C					
FSH156	Maternal history of alcoholic hepatitis					
FSH157	Maternal history of Hepatitis type unknown					
FSH158	Maternal history of gentiurinary disease					
FSH159	Maternal history of kidney stones					
FSH160	Maternal history of urinary tract infection					
FSH161	Maternal history of pyelonephritis					
FSH162	Maternal history of gynecologic disease					
FSH163	Maternal history of dysfunctional uterine bleeding					
FSH164	Maternal history of ectopic pregnancy					
FSH165	Maternal history of endometriosis					
FSH166	Maternal history of infertility					
FSH167	Maternal history of ovarian cysts					
FSH168	Maternal history of ovarian torsion					
FSH169	Maternal history of pelvic inflammatory disease					
FSH170	Maternal history of polycystic ovary disease					
FSH171	Maternal history of post partum hemorrhage					
FSH172	Maternal history of uterine fibroid					
FSH173	Maternal history of Gravida:					
FSH174	Maternal history of Para:					
FSH175	Maternal history of Term births:					
FSH176	Maternal history of Premature births:					
FSH177	Maternal history of Abortions:					
FSH178	Maternal history of Living:					
FSH179	Maternal history of hematology disorder					
FSH180	Maternal history of aplastic anemia					
FSH181	Maternal history of hemolytic anemia					
FSH182	Maternal history of iron deficiency anemia					
FSH183	Maternal history of pernicious anemia					
FSH184	Maternal history of Sickle cell: sickle beta thalassemia					
FSH185	Maternal history of sickle cell trait					
FSH186	Maternal history of sickle cell C disease					
FSH187	Maternal history of sickle cell SS					
FSH188	Maternal history of hemophilia A (classic)					
FSH189	Maternal history of hemophilia B (Christmas Disease)					
FSH190	Maternal history of Henoch-Schonlein purpura					
FSH191	Maternal history of idiopathic thrombocytopenic purpura					
FSH192	Maternal history of HIV					
FSH193	Maternal history of AIDS defining illness					
FSH194	Maternal history of upper respiratory candidiasis					
FSH195	Maternal history of pneumocystis pneumonia					
FSH196	Maternal history of cysticercosis					
FSH197	Maternal history of Kaposi''s					
FSH198	Maternal history of central nervous system toxoplasmosis					
FSH199	Maternal history of cytomegalovirus retinitis					
FSH200	Maternal history of progressive multifocal leukoencephalopathy					
FSH201	Maternal history of hyperlipidemia					
FSH202	Maternal history of high cholesterol					
FSH203	Maternal history of high triglycerides					
FSH204	Maternal history of hypertension					
FSH205	Maternal history of infectious disease					
FSH206	Maternal history of herpes simplex					
FSH207	Maternal history of herpes zoster					
FSH208	Maternal history of Lyme''s disease					
FSH209	Maternal history of methicillin resistant staphylococcus aureus					
FSH210	Maternal history of mononucleosis					
FSH211	Maternal history of tuberculosis					
FSH212	Maternal history of vancomycin resistance enterococci					
FSH213	Maternal history of clostridium difficile					
FSH214	Maternal history of helicobacter pylori					
FSH215	Maternal history of malignancy					
FSH216	Maternal history of malignancy - primary site adrenal					
FSH217	Maternal history of malignancy - primary site bone					
FSH218	Maternal history of malignancy - primary site brain					
FSH219	Maternal history of malignancy - primary site breast					
FSH220	Maternal history of malignancy - primary site cervical					
FSH221	Maternal history of malignancy - primary site colon					
FSH222	Maternal history of malignancy - primary site esophagus					
FSH223	Maternal history of malignancy - primary site gallbladder					
FSH224	Maternal history of malignancy - primary site gastric					
FSH225	Maternal history of malignancy - gastrointestinal					
FSH226	Maternal history of malignancy - primary site head and neck					
FSH227	Maternal history of malignancy - primary site kidney					
FSH228	Maternal history of malignancy - primary site laryngeal					
FSH229	Maternal history of malignancy - primary site liver					
FSH230	Maternal history of malignancy - primary site lung					
FSH231	Maternal history of malignancy - primary site melanoma					
FSH232	Maternal history of malignancy - primary site nose					
FSH233	Maternal history of malignancy - primary site oropharyngeal					
FSH234	Maternal history of malignancy - primary site ovarian					
FSH235	Maternal history of malignancy - primary site pancreas					
FSH236	Maternal history of malignancy - primary site prostate					
FSH237	Maternal history of malignancy - primary site rectal					
FSH238	Maternal history of malignancy - primary site renal					
FSH239	Maternal history of malignancy - primary site skin					
FSH240	Maternal history of malignancy - primary site spine					
FSH241	Maternal history of malignancy - primary site testicle					
FSH242	Maternal history of malignancy - primary site uterus					
FSH243	Maternal history of acute lymphoblastic leukemia					
FSH244	Maternal history of acute myeloid leukemia					
FSH245	Maternal history of chronic lymphocytic leukemia					
FSH246	Maternal history of chronic myelogenous leukemia					
FSH247	Maternal history of lymphoma					
FSH248	Maternal history of melanoma					
FSH249	Maternal history of multiple myeloma					
FSH250	Maternal history of sarcoma					
FSH251	Maternal history of carcinoid					
FSH252	Maternal history of Kaposi''s sarcoma					
FSH253	Maternal history of musculoskeletal disorder					
FSH254	Maternal history of ankylosing spondylitis					
FSH255	Maternal history of chronic back pain					
FSH256	Maternal history of bursitis					
FSH257	Maternal history of carpal tunnel					
FSH258	Maternal history of fibromyalgia					
FSH259	Maternal history of gout					
FSH260	Maternal history of muscular dystrophy					
FSH261	Maternal history of osteoarthritis					
FSH262	Maternal history of osteogenesis imperfecta					
FSH263	Maternal history of osteomyelitis					
FSH264	Maternal history of osteoporosis					
FSH265	Maternal history of polymyalgia rheumatica					
FSH266	Maternal history of rheumatoid arthritis					
FSH267	Maternal history of rotator cuff injury					
FSH268	Maternal history of sacroiliitis					
FSH269	Maternal history of septic arthritis					
FSH270	Maternal history of spinal stenosis					
FSH271	Maternal history of spondylolisthesis					
FSH272	Maternal history of tendonitis					
FSH273	Maternal history of neurologic disorder					
FSH274	Maternal history of Alzheimer''s disease					
FSH275	Maternal history of aneurysm					
FSH276	Maternal history of aphasia					
FSH277	Maternal history of apnea					
FSH278	Maternal history of Autism					
FSH279	Maternal history of central nervous system toxoplasmosis					
FSH280	Maternal history of cysticercosis					
FSH281	Maternal history of hemorrhagic cerebral vascular accident					
FSH282	Maternal history of ischemic cerebral vascular accident					
FSH283	Maternal history of dementia					
FSH284	Maternal history of dysphasia					
FSH285	Maternal history of Epilepsy					
FSH286	Maternal history of intracranial hemorrhage at birth					
FSH287	Maternal history of intracranial hemorrhage secondary to trauma					
FSH288	Maternal history of spontaneous intracranial hemorrhage					
FSH289	Maternal history of meningitis					
FSH290	Maternal history of bacterial meningitis					
FSH291	Maternal history of viral meningitis					
FSH292	Maternal history of mental retardation					
FSH293	Maternal history of migraine headaches					
FSH294	Maternal history of multi-infarct dementia					
FSH295	Maternal history of multiple sclerosis					
FSH296	Maternal history of myasthenia gravis					
FSH297	Maternal history of organic brain syndrome					
FSH298	Maternal history of paraplegia					
FSH299	Maternal history of Parkinson''s disease					
FSH300	Maternal history of peripheral neuropathy					
FSH301	Maternal history of Polio					
FSH302	Maternal history of pseudotumor cerebri					
FSH303	Maternal history of quadriplegia					
FSH304	Maternal history of generalized seizures					
FSH305	Maternal history of partial-complex seizures					
FSH306	Maternal history of febrile seizures					
FSH307	Maternal history of post-traumatic seizures					
FSH308	Maternal history of sleep apnea					
FSH309	Maternal history of spinal cord injury					
FSH310	Maternal history of spinal stenosis					
FSH311	Maternal history of transient ischemic attack					
FSH312	Maternal history of tremors					
FSH313	Maternal history of vertigo					
FSH314	Maternal history of VP shunt					
FSH315	Maternal history of obesity					
FSH316	Maternal history of pulmonary disease					
FSH317	Maternal history of adult respiratory distress syndrome					
FSH318	Maternal history of aspiration					
FSH319	Maternal history of asthma					
FSH320	Maternal history of chronic obstructive pulmonary disease					
FSH321	Maternal history of chronic bronchitis					
FSH322	Maternal history of emphysema					
FSH323	Maternal history of pleural effusion					
FSH324	Maternal history of pneumocystosis					
FSH325	Maternal history of pneumonia					
FSH326	Maternal history of pulmonary embolism					
FSH327	Maternal history of pulmonary fibrosis					
FSH328	Maternal history of pulmonary hypertension					
FSH329	Maternal history of tuberculosis treated					
FSH330	Maternal history of tuberculosis  currently under treatment					
FSH331	Maternal history of tuberculosis untreated					
FSH332	Maternal history of renal disease					
FSH333	Maternal history of end stage renal disease					
FSH334	Maternal history of glomerulonephritis					
FSH335	Maternal history of horseshoe kidney					
FSH336	Maternal history of insufficiency					
FSH337	Maternal history of kidney stone(s)					
FSH338	Maternal history of nephrotic syndrome					
FSH339	Maternal history of polycystic kidney					
FSH340	Maternal history of failure on hemodialysis					
FSH341	Maternal history of failure on peritoneal dialysis					
FSH342	Maternal history of sexually transmitted disease					
FSH343	Maternal history of chlamydia					
FSH344	Maternal history of gonorrhea					
FSH345	Maternal history of human papillomavirus					
FSH346	Maternal history of pelvic inflammatory disease					
FSH347	Maternal history of trichomonas					
FSH348	Maternal history of tubo-ovarian abscess					
FSH349	Maternal history of syphilis					
FSH350	Maternal history of skin disease					
FSH351	Maternal history of acne vulgaris					
FSH352	Maternal history of atopic dermatitis					
FSH353	Maternal history of birthmarks					
FSH354	Maternal history of superficial burns					
FSH355	Maternal history of partial thickness burns					
FSH356	Maternal history of full thickness burns					
FSH357	Maternal history of melanoma					
FSH358	Maternal history of basilar cell carcinoma					
FSH359	Maternal history of squamous cell carcinoma					
FSH360	Maternal history of carbuncles					
FSH361	Maternal history of ectodermal dysplasia					
FSH362	Maternal history of eczema					
FSH363	Maternal history of epidermolysis bullosa					
FSH364	Maternal history of furnuncles					
FSH365	Maternal history of hidradenitis suppurativa					
FSH366	Maternal history of ichthyosi					
FSH367	Maternal history of impetigo					
FSH368	Maternal history of keratosis pilaris					
FSH369	Maternal history of leprosy					
FSH370	Maternal history of molluscum contagiosum					
FSH371	Maternal history of pemphigus vulgaris					
FSH372	Maternal history of pityriasis rosea					
FSH373	Maternal history of pityriasis veriscolor					
FSH374	Maternal history of poison ivy					
FSH375	Maternal history of poison oak					
FSH376	Maternal history of poison sumac					
FSH377	Maternal history of polymorphous light eruption					
FSH378	Maternal history of pressure ulcers					
FSH379	Maternal history of psoriasis					
FSH380	Maternal history of rosacea					
FSH381	Maternal history of rubella					
FSH382	Maternal history of rubeola					
FSH383	Maternal history of scabies					
FSH384	Maternal history of scleroderma					
FSH385	Maternal history of shingles					
FSH386	Maternal history of tinea capitus					
FSH387	Maternal history of tinea cruris					
FSH388	Maternal history of tinea corporis					
FSH389	Maternal history of tinea pedis					
FSH390	Maternal history of vitiligo					
FSH391	Maternal history of vasular disease					
FSH392	Maternal history of abdominal aortic aneurysm					
FSH393	Maternal history of carotid plaques					
FSH394	Maternal history of carotid stenosis					
FSH395	Maternal history of claudication					
FSH396	Maternal history of deep vein thrombosis					
FSH397	Maternal history of phlebitis					
FSH398	Maternal history of peripheral vascular disease					
FSH399	Maternal history of thoracic aorta dissection					
FSH400	Maternal history of varicose leg ulcers					
FSH401	Paternal history of angina					
FSH402	Paternal history of cardiac arrest					
FSH403	Paternal history of coronary artery disease					
FSH404	Paternal history of cardiomyopathy					
FSH405	Paternal history of carotid plaques					
FSH406	Paternal history of congestive heart failure					
FSH407	Paternal history of hypotension					
FSH408	Paternal history of myocardial infarction					
FSH409	Paternal history of Rheumatic heart disease					
FSH410	Paternal history of thoracoabdominal aneurysm					
FSH411	Paternal history of arrhythmia					
FSH412	Paternal history of unspecified arrhythmia					
FSH413	Paternal history of arrhythmia, atrial fibrillation					
FSH414	Paternal history of arrhythmia, premature ventricular contractions					
FSH415	Paternal history of arrhythmia, supraventricular tachycardia					
FSH416	Paternal history of arrhythmia, ventricular tachycardia					
FSH417	Paternal history of arrhythmia, Wolf-Parkinson-White					
FSH418	Paternal history of OtherPaternal history of other arrhythmia					
FSH419	Paternal history of Valvular heart disease					
FSH420	Paternal history of unspecified valvular heart disease					
FSH421	Paternal history of valvular heart disease mitral valve prolapse					
FSH422	Paternal history of valvular heart disease, mitral valve regurgitation					
FSH423	Paternal history of valvular heart disease, aortic stenosis					
FSH424	Paternal history of valvular heart disease, aortic regurgitation					
FSH425	Paternal history of valvular heart disease, tricuspid regurgitation					
FSH426	Paternal history of angioplasty					
FSH427	Paternal history of  Stent					
FSH428	Paternal history of Pacemaker					
FSH429	Paternal history of AICD					
FSH430	Paternal history of collagen vascular disease					
FSH431	Paternal history of Lupus					
FSH432	Paternal history of Discoid (cutaneous)					
FSH433	Paternal history of Discoid (systemic)					
FSH434	Paternal history of Scleroderma					
FSH435	Paternal history of Polymyositis					
FSH436	Paternal history of Dermatomyositis					
FSH437	Paternal history of connective tissue disease					
FSH438	Paternal history of Marfan''s					
FSH439	Paternal history of Ehlers Danlos					
FSH440	Paternal history of diabetes					
FSH441	Paternal history of diabetes Type I					
FSH442	Paternal history of diabetes Type II					
FSH443	Paternal history of diabetes diet controlled					
FSH444	Paternal history of diabetes on insulin					
FSH445	Paternal history of diabetes not currently on treatment					
FSH446	Paternal history of diabetes with neuropathy					
FSH447	Paternal history of diabetes noncompliant with treatment regime					
FSH448	Paternal history of diabetes hypoglycemia					
FSH449	Paternal history of blindness					
FSH450	Paternal history of cytomegalovirus retinitis					
FSH451	Paternal history of corneal abrasion					
FSH452	Paternal history of deafness					
FSH453	Paternal history of glaucoma					
FSH454	Paternal history of labyrinthitis					
FSH455	Paternal history of otitis externa					
FSH456	Paternal history of otitis media					
FSH457	Paternal history of strep pharyngitis					
FSH458	Paternal history of temporomandibular joint pain					
FSH459	Paternal history of tinnitus					
FSH460	Paternal history of tonsillitis					
FSH461	Paternal history of endocrine disease					
FSH462	Paternal history of pituitary disorder					
FSH463	Paternal history of hypothyroidism					
FSH464	Paternal history of hyperthyroidism					
FSH465	Paternal history of hypoparathyroidism					
FSH466	Paternal history of hyperparathyroidism					
FSH467	Paternal history of hypoadrenalism (Addison''s)					
FSH468	Paternal history of hyperadrenalism (Cushing''s)					
FSH469	Paternal history of pheochromocytoma					
FSH470	Paternal history of carcinoid					
FSH471	Paternal history of gastrointestinal disease					
FSH472	Paternal history of bowel obstruction					
FSH473	Paternal history of cirrhosis					
FSH474	Paternal history of diverticulosis					
FSH475	Paternal history of diverticulitis					
FSH476	Paternal history of esophageal stricture					
FSH477	Paternal history of gallstones					
FSH478	Paternal history of gastritis					
FSH479	Paternal history of hernia					
FSH480	Paternal history of hiatal hernia					
FSH481	Paternal history of upper gastrointestinal bleed					
FSH482	Paternal history of lower gastrointestinal bleed					
FSH483	Paternal history of esophageal varices					
FSH484	Paternal history of hemorrhoids					
FSH485	Paternal history of gastroesophageal reflux disease					
FSH486	Paternal history of irritable bowel syndrome					
FSH487	Paternal history of inflammatory bowel disease: Crohn''s					
FSH488	Paternal history of inflammatory bowel disease: ulcerative colitis					
FSH489	Paternal history of pancreatitis					
FSH490	Paternal history of peptic ulcer disease					
FSH491	Paternal history of volvulus					
FSH492	Paternal history of colitis					
FSH493	Paternal history of gastroparesis					
FSH494	Paternal history of malabsorption					
FSH495	Paternal history of Hepatitis A					
FSH496	Paternal history of Hepatitis B					
FSH497	Paternal history of Hepatitis C					
FSH498	Paternal history of alcoholic hepatitis					
FSH499	Paternal history of Hepatitis type unknown					
FSH500	Paternal history of gentiurinary disease					
FSH501	Paternal history of kidney stones					
FSH502	Paternal history of urinary tract infection					
FSH503	Paternal history of pyelonephritis					
FSH521	Paternal history of hematology disorder					
FSH522	Paternal history of aplastic anemia					
FSH523	Paternal history of hemolytic anemia					
FSH524	Paternal history of iron deficiency anemia					
FSH525	Paternal history of pernicious anemia					
FSH526	Paternal history of Sickle cell: sickle beta thalassemia					
FSH527	Paternal history of sickle cell trait					
FSH528	Paternal history of sickle cell C disease					
FSH529	Paternal history of sickle cell SS					
FSH530	Paternal history of hemophilia A (classic)					
FSH531	Paternal history of hemophilia B (Christmas Disease)					
FSH532	Paternal history of Henoch-Schonlein purpura					
FSH533	Paternal history of idiopathic thrombocytopenic purpura					
FSH534	Paternal history of HIV					
FSH535	Paternal history of AIDS defining illness					
FSH536	Paternal history of upper respiratory candidiasis					
FSH537	Paternal history of pneumocystis pneumonia					
FSH538	Paternal history of cysticercosis					
FSH539	Paternal history of Kaposi''s					
FSH540	Paternal history of central nervous system toxoplasmosis					
FSH541	Paternal history of cytomegalovirus retinitis					
FSH542	Paternal history of progressive multifocal leukoencephalopathy					
FSH543	Paternal history of hyperlipidemia					
FSH544	Paternal history of high cholesterol					
FSH545	Paternal history of high triglycerides					
FSH546	Paternal history of hypertension					
FSH547	Paternal history of infectious disease					
FSH548	Paternal history of herpes simplex					
FSH549	Paternal history of herpes zoster					
FSH550	Paternal history of Lyme''s disease					
FSH551	Paternal history of methicillin resistant staphylococcus aureus					
FSH552	Paternal history of mononucleosis					
FSH553	Paternal history of tuberculosis					
FSH554	Paternal history of vancomycin resistance enterococci					
FSH555	Paternal history of clostridium difficile					
FSH556	Paternal history of helicobacter pylori					
FSH557	Paternal history of malignancy					
FSH558	Paternal history of malignancy - primary site adrenal					
FSH559	Paternal history of malignancy - primary site bone					
FSH560	Paternal history of malignancy - primary site brain					
FSH561	Paternal history of malignancy - primary site breast					
FSH562	Paternal history of malignancy - primary site cervical					
FSH563	Paternal history of malignancy - primary site colon					
FSH564	Paternal history of malignancy - primary site esophagus					
FSH565	Paternal history of malignancy - primary site gallbladder					
FSH566	Paternal history of malignancy - primary site gastric					
FSH567	Paternal history of malignancy - gastrointestinal					
FSH568	Paternal history of malignancy - primary site head and neck					
FSH569	Paternal history of malignancy - primary site kidney					
FSH570	Paternal history of malignancy - primary site laryngeal					
FSH571	Paternal history of malignancy - primary site liver					
FSH572	Paternal history of malignancy - primary site lung					
FSH573	Paternal history of malignancy - primary site melanoma					
FSH574	Paternal history of malignancy - primary site nose					
FSH575	Paternal history of malignancy - primary site oropharyngeal					
FSH576	Paternal history of malignancy - primary site ovarian					
FSH577	Paternal history of malignancy - primary site pancreas					
FSH578	Paternal history of malignancy - primary site prostate					
FSH579	Paternal history of malignancy - primary site rectal					
FSH580	Paternal history of malignancy - primary site renal					
FSH581	Paternal history of malignancy - primary site skin					
FSH582	Paternal history of malignancy - primary site spine					
FSH583	Paternal history of malignancy - primary site testicle					
FSH584	Paternal history of malignancy - primary site uterus					
FSH585	Paternal history of acute lymphoblastic leukemia					
FSH586	Paternal history of acute myeloid leukemia					
FSH587	Paternal history of chronic lymphocytic leukemia					
FSH588	Paternal history of chronic myelogenous leukemia					
FSH589	Paternal history of lymphoma					
FSH590	Paternal history of melanoma					
FSH591	Paternal history of multiple myeloma					
FSH592	Paternal history of sarcoma					
FSH593	Paternal history of carcinoid					
FSH594	Paternal history of Kaposi''s sarcoma					
FSH595	Paternal history of musculoskeletal disorder					
FSH596	Paternal history of ankylosing spondylitis					
FSH597	Paternal history of chronic back pain					
FSH598	Paternal history of bursitis					
FSH599	Paternal history of carpal tunnel					
FSH600	Paternal history of fibromyalgia					
FSH601	Paternal history of gout					
FSH602	Paternal history of muscular dystrophy					
FSH603	Paternal history of osteoarthritis					
FSH604	Paternal history of osteogenesis imperfecta					
FSH605	Paternal history of osteomyelitis					
FSH606	Paternal history of osteoporosis					
FSH607	Paternal history of polymyalgia rheumatica					
FSH608	Paternal history of rheumatoid arthritis					
FSH609	Paternal history of rotator cuff injury					
FSH610	Paternal history of sacroiliitis					
FSH611	Paternal history of septic arthritis					
FSH612	Paternal history of spinal stenosis					
FSH613	Paternal history of spondylolisthesis					
FSH614	Paternal history of tendonitis					
FSH615	Paternal history of neurologic disorder					
FSH616	Paternal history of Alzheimer''s disease					
FSH617	Paternal history of aneurysm					
FSH618	Paternal history of aphasia					
FSH619	Paternal history of apnea					
FSH620	Paternal history of Autism					
FSH621	Paternal history of central nervous system toxoplasmosis					
FSH622	Paternal history of cysticercosis					
FSH623	Paternal history of hemorrhagic cerebral vascular accident					
FSH624	Paternal history of ischemic cerebral vascular accident					
FSH625	Paternal history of dementia					
FSH626	Paternal history of dysphasia					
FSH627	Paternal history of Epilepsy					
FSH628	Paternal history of intracranial hemorrhage at birth					
FSH629	Paternal history of intracranial hemorrhage secondary to trauma					
FSH630	Paternal history of spontaneous intracranial hemorrhage					
FSH631	Paternal history of meningitis					
FSH632	Paternal history of bacterial meningitis					
FSH633	Paternal history of viral meningitis					
FSH634	Paternal history of mental retardation					
FSH635	Paternal history of migraine headaches					
FSH636	Paternal history of multi-infarct dementia					
FSH637	Paternal history of multiple sclerosis					
FSH638	Paternal history of myasthenia gravis					
FSH639	Paternal history of organic brain syndrome					
FSH640	Paternal history of paraplegia					
FSH641	Paternal history of Parkinson''s disease					
FSH642	Paternal history of peripheral neuropathy					
FSH643	Paternal history of Polio					
FSH644	Paternal history of pseudotumor cerebri					
FSH645	Paternal history of quadriplegia					
FSH646	Paternal history of generalized seizures					
FSH647	Paternal history of partial-complex seizures					
FSH648	Paternal history of febrile seizures					
FSH649	Paternal history of post-traumatic seizures					
FSH650	Paternal history of sleep apnea					
FSH651	Paternal history of spinal cord injury					
FSH652	Paternal history of spinal stenosis					
FSH653	Paternal history of transient ischemic attack					
FSH654	Paternal history of tremors					
FSH655	Paternal history of vertigo					
FSH656	Paternal history of VP shunt					
FSH657	Paternal history of obesity					
FSH658	Paternal history of pulmonary disease					
FSH659	Paternal history of adult respiratory distress syndrome					
FSH660	Paternal history of aspiration					
FSH661	Paternal history of asthma					
FSH662	Paternal history of chronic obstructive pulmonary disease					
FSH663	Paternal history of chronic bronchitis					
FSH664	Paternal history of emphysema					
FSH665	Paternal history of pleural effusion					
FSH666	Paternal history of pneumocystosis					
FSH667	Paternal history of pneumonia					
FSH668	Paternal history of pulmonary embolism					
FSH669	Paternal history of pulmonary fibrosis					
FSH670	Paternal history of pulmonary hypertension					
FSH671	Paternal history of tuberculosis treated					
FSH672	Paternal history of tuberculosis  currently under treatment					
FSH673	Paternal history of tuberculosis untreated					
FSH674	Paternal history of renal disease					
FSH675	Paternal history of end stage renal disease					
FSH676	Paternal history of glomerulonephritis					
FSH677	Paternal history of horseshoe kidney					
FSH678	Paternal history of insufficiency					
FSH679	Paternal history of kidney stone(s)					
FSH680	Paternal history of nephrotic syndrome					
FSH681	Paternal history of polycystic kidney					
FSH682	Paternal history of failure on hemodialysis					
FSH683	Paternal history of failure on peritoneal dialysis					
FSH684	Paternal history of sexually transmitted disease					
FSH685	Paternal history of chlamydia					
FSH686	Paternal history of gonorrhea					
FSH687	Paternal history of human papillomavirus					
FSH688	Paternal history of pelvic inflammatory disease					
FSH689	Paternal history of trichomonas					
FSH690	Paternal history of tubo-ovarian abscess					
FSH691	Paternal history of syphilis					
FSH692	Paternal history of skin disease					
FSH693	Paternal history of acne vulgaris					
FSH694	Paternal history of atopic dermatitis					
FSH695	Paternal history of birthmarks					
FSH696	Paternal history of superficial burns					
FSH697	Paternal history of partial thickness burns					
FSH698	Paternal history of full thickness burns					
FSH699	Paternal history of melanoma					
FSH700	Paternal history of basilar cell carcinoma					
FSH701	Paternal history of squamous cell carcinoma					
FSH702	Paternal history of carbuncles					
FSH703	Paternal history of ectodermal dysplasia					
FSH704	Paternal history of eczema					
FSH705	Paternal history of epidermolysis bullosa					
FSH706	Paternal history of furnuncles					
FSH707	Paternal history of hidradenitis suppurativa					
FSH708	Paternal history of ichthyosi					
FSH709	Paternal history of impetigo					
FSH710	Paternal history of keratosis pilaris					
FSH711	Paternal history of leprosy					
FSH712	Paternal history of molluscum contagiosum					
FSH713	Paternal history of pemphigus vulgaris					
FSH714	Paternal history of pityriasis rosea					
FSH715	Paternal history of pityriasis veriscolor					
FSH716	Paternal history of poison ivy					
FSH717	Paternal history of poison oak					
FSH718	Paternal history of poison sumac					
FSH719	Paternal history of polymorphous light eruption					
FSH720	Paternal history of pressure ulcers					
FSH721	Paternal history of psoriasis					
FSH722	Paternal history of rosacea					
FSH723	Paternal history of rubella					
FSH724	Paternal history of rubeola					
FSH725	Paternal history of scabies					
FSH726	Paternal history of scleroderma					
FSH727	Paternal history of shingles					
FSH728	Paternal history of tinea capitus					
FSH729	Paternal history of tinea cruris					
FSH730	Paternal history of tinea corporis					
FSH731	Paternal history of tinea pedis					
FSH732	Paternal history of vitiligo					
FSH733	Paternal history of vasular disease					
FSH734	Paternal history of abdominal aortic aneurysm					
FSH735	Paternal history of carotid plaques					
FSH736	Paternal history of carotid stenosis					
FSH737	Paternal history of claudication					
FSH738	Paternal history of deep vein thrombosis					
FSH739	Paternal history of phlebitis					
FSH740	Paternal history of peripheral vascular disease					
FSH741	Paternal history of thoracic aorta dissection					
FSH742	Paternal history of varicose leg ulcers					
FSH1426	Sibling history of angina					
FSH743	Sibling history of cardiac arrest					
FSH744	Sibling history of coronary artery disease					
FSH745	Sibling history of cardiomyopathy					
FSH746	Sibling history of carotid plaques					
FSH747	Sibling history of congestive heart failure					
FSH748	Sibling history of hypotension					
FSH749	Sibling history of myocardial infarction					
FSH750	Sibling history of Rheumatic heart disease					
FSH751	Sibling history of thoracoabdominal aneurysm					
FSH752	Sibling history of arrhythmia					
FSH753	Sibling history of unspecified arrhythmia					
FSH754	Sibling history of arrhythmia, atrial fibrillation					
FSH755	Sibling history of arrhythmia, premature ventricular contractions					
FSH756	Sibling history of arrhythmia, supraventricular tachycardia					
FSH757	Sibling history of arrhythmia, ventricular tachycardia					
FSH758	Sibling history of arrhythmia, Wolf-Parkinson-White					
FSH759	Sibling history of OtherSibling history of other arrhythmia					
FSH760	Sibling history of Valvular heart disease					
FSH761	Sibling history of unspecified valvular heart disease					
FSH762	Sibling history of valvular heart disease mitral valve prolapse					
FSH763	Sibling history of valvular heart disease, mitral valve regurgitation					
FSH764	Sibling history of valvular heart disease, aortic stenosis					
FSH765	Sibling history of valvular heart disease, aortic regurgitation					
FSH766	Sibling history of valvular heart disease, tricuspid regurgitation					
FSH767	Sibling history of angioplasty					
FSH768	Sibling history of  Stent					
FSH769	Sibling history of Pacemaker					
FSH770	Sibling history of AICD					
FSH771	Sibling history of collagen vascular disease					
FSH772	Sibling history of Lupus					
FSH773	Sibling history of Discoid (cutaneous)					
FSH774	Sibling history of Discoid (systemic)					
FSH775	Sibling history of Scleroderma					
FSH776	Sibling history of Polymyositis					
FSH777	Sibling history of Dermatomyositis					
FSH778	Sibling history of connective tissue disease					
FSH779	Sibling history of Marfan''s					
FSH780	Sibling history of Ehlers Danlos					
FSH781	Sibling history of diabetes					
FSH782	Sibling history of diabetes Type I					
FSH783	Sibling history of diabetes Type II					
FSH784	Sibling history of diabetes diet controlled					
FSH785	Sibling history of diabetes on insulin					
FSH786	Sibling history of diabetes not currently on treatment					
FSH787	Sibling history of diabetes with neuropathy					
FSH788	Sibling history of diabetes noncompliant with treatment regime					
FSH789	Sibling history of diabetes hypoglycemia					
FSH790	Sibling history of blindness					
FSH791	Sibling history of cytomegalovirus retinitis					
FSH792	Sibling history of corneal abrasion					
FSH793	Sibling history of deafness					
FSH794	Sibling history of glaucoma					
FSH795	Sibling history of labyrinthitis					
FSH796	Sibling history of otitis externa					
FSH797	Sibling history of otitis media					
FSH798	Sibling history of strep pharyngitis					
FSH799	Sibling history of temporomandibular joint pain					
FSH800	Sibling history of tinnitus					
FSH801	Sibling history of tonsillitis					
FSH802	Sibling history of endocrine disease					
FSH803	Sibling history of pituitary disorder					
FSH804	Sibling history of hypothyroidism					
FSH805	Sibling history of hyperthyroidism					
FSH806	Sibling history of hypoparathyroidism					
FSH807	Sibling history of hyperparathyroidism					
FSH808	Sibling history of hypoadrenalism (Addison''s)					
FSH809	Sibling history of hyperadrenalism (Cushing''s)					
FSH810	Sibling history of pheochromocytoma					
FSH811	Sibling history of carcinoid					
FSH812	Sibling history of gastrointestinal disease					
FSH813	Sibling history of bowel obstruction					
FSH814	Sibling history of cirrhosis					
FSH815	Sibling history of diverticulosis					
FSH816	Sibling history of diverticulitis					
FSH817	Sibling history of esophageal stricture					
FSH818	Sibling history of gallstones					
FSH819	Sibling history of gastritis					
FSH820	Sibling history of hernia					
FSH821	Sibling history of hiatal hernia					
FSH822	Sibling history of upper gastrointestinal bleed					
FSH823	Sibling history of lower gastrointestinal bleed					
FSH824	Sibling history of esophageal varices					
FSH825	Sibling history of hemorrhoids					
FSH826	Sibling history of gastroesophageal reflux disease					
FSH827	Sibling history of irritable bowel syndrome					
FSH828	Sibling history of inflammatory bowel disease: Crohn''s					
FSH829	Sibling history of inflammatory bowel disease: ulcerative colitis					
FSH830	Sibling history of pancreatitis					
FSH831	Sibling history of peptic ulcer disease					
FSH832	Sibling history of volvulus					
FSH833	Sibling history of colitis					
FSH834	Sibling history of gastroparesis					
FSH835	Sibling history of malabsorption					
FSH836	Sibling history of Hepatitis A					
FSH837	Sibling history of Hepatitis B					
FSH838	Sibling history of Hepatitis C					
FSH839	Sibling history of alcoholic hepatitis					
FSH840	Sibling history of Hepatitis type unknown					
FSH841	Sibling history of gentiurinary disease					
FSH842	Sibling history of kidney stones					
FSH843	Sibling history of urinary tract infection					
FSH844	Sibling history of pyelonephritis					
FSH845	Sibling history of gynecologic disease					
FSH846	Sibling history of dysfunctional uterine bleeding					
FSH847	Sibling history of ectopic pregnancy					
FSH848	Sibling history of endometriosis					
FSH849	Sibling history of infertility					
FSH850	Sibling history of ovarian cysts					
FSH851	Sibling history of ovarian torsion					
FSH852	Sibling history of pelvic inflammatory disease					
FSH853	Sibling history of polycystic ovary disease					
FSH854	Sibling history of post partum hemorrhage					
FSH855	Sibling history of uterine fibroid					
FSH856	Sibling history of Gravida:					
FSH857	Sibling history of Para:					
FSH858	Sibling history of Term births:					
FSH859	Sibling history of Premature births:					
FSH860	Sibling history of Abortions:					
FSH861	Sibling history of Living:					
FSH862	Sibling history of hematology disorder					
FSH863	Sibling history of aplastic anemia					
FSH864	Sibling history of hemolytic anemia					
FSH865	Sibling history of iron deficiency anemia					
FSH866	Sibling history of pernicious anemia					
FSH867	Sibling history of Sickle cell: sickle beta thalassemia					
FSH868	Sibling history of sickle cell trait					
FSH869	Sibling history of sickle cell C disease					
FSH870	Sibling history of sickle cell SS					
FSH871	Sibling history of hemophilia A (classic)					
FSH872	Sibling history of hemophilia B (Christmas Disease)					
FSH873	Sibling history of Henoch-Schonlein purpura					
FSH874	Sibling history of idiopathic thrombocytopenic purpura					
FSH875	Sibling history of HIV					
FSH876	Sibling history of AIDS defining illness					
FSH877	Sibling history of upper respiratory candidiasis					
FSH878	Sibling history of pneumocystis pneumonia					
FSH879	Sibling history of cysticercosis					
FSH880	Sibling history of Kaposi''s					
FSH881	Sibling history of central nervous system toxoplasmosis					
FSH882	Sibling history of cytomegalovirus retinitis					
FSH883	Sibling history of progressive multifocal leukoencephalopathy					
FSH884	Sibling history of hyperlipidemia					
FSH885	Sibling history of high cholesterol					
FSH886	Sibling history of high triglycerides					
FSH887	Sibling history of hypertension					
FSH888	Sibling history of infectious disease					
FSH889	Sibling history of herpes simplex					
FSH890	Sibling history of herpes zoster					
FSH891	Sibling history of Lyme''s disease					
FSH892	Sibling history of methicillin resistant staphylococcus aureus					
FSH893	Sibling history of mononucleosis					
FSH894	Sibling history of tuberculosis					
FSH895	Sibling history of vancomycin resistance enterococci					
FSH896	Sibling history of clostridium difficile					
FSH897	Sibling history of helicobacter pylori					
FSH898	Sibling history of malignancy					
FSH899	Sibling history of malignancy - primary site adrenal					
FSH900	Sibling history of malignancy - primary site bone					
FSH901	Sibling history of malignancy - primary site brain					
FSH902	Sibling history of malignancy - primary site breast					
FSH903	Sibling history of malignancy - primary site cervical					
FSH904	Sibling history of malignancy - primary site colon					
FSH905	Sibling history of malignancy - primary site esophagus					
FSH906	Sibling history of malignancy - primary site gallbladder					
FSH907	Sibling history of malignancy - primary site gastric					
FSH908	Sibling history of malignancy - gastrointestinal					
FSH909	Sibling history of malignancy - primary site head and neck					
FSH910	Sibling history of malignancy - primary site kidney					
FSH911	Sibling history of malignancy - primary site laryngeal					
FSH912	Sibling history of malignancy - primary site liver					
FSH913	Sibling history of malignancy - primary site lung					
FSH914	Sibling history of malignancy - primary site melanoma					
FSH915	Sibling history of malignancy - primary site nose					
FSH916	Sibling history of malignancy - primary site oropharyngeal					
FSH917	Sibling history of malignancy - primary site ovarian					
FSH918	Sibling history of malignancy - primary site pancreas					
FSH919	Sibling history of malignancy - primary site prostate					
FSH920	Sibling history of malignancy - primary site rectal					
FSH921	Sibling history of malignancy - primary site renal					
FSH922	Sibling history of malignancy - primary site skin					
FSH923	Sibling history of malignancy - primary site spine					
FSH924	Sibling history of malignancy - primary site testicle					
FSH925	Sibling history of malignancy - primary site uterus					
FSH926	Sibling history of acute lymphoblastic leukemia					
FSH927	Sibling history of acute myeloid leukemia					
FSH928	Sibling history of chronic lymphocytic leukemia					
FSH929	Sibling history of chronic myelogenous leukemia					
FSH930	Sibling history of lymphoma					
FSH931	Sibling history of melanoma					
FSH932	Sibling history of multiple myeloma					
FSH933	Sibling history of sarcoma					
FSH934	Sibling history of carcinoid					
FSH935	Sibling history of Kaposi''s sarcoma					
FSH936	Sibling history of musculoskeletal disorder					
FSH937	Sibling history of ankylosing spondylitis					
FSH938	Sibling history of chronic back pain					
FSH939	Sibling history of bursitis					
FSH940	Sibling history of carpal tunnel					
FSH941	Sibling history of fibromyalgia					
FSH942	Sibling history of gout					
FSH943	Sibling history of muscular dystrophy					
FSH944	Sibling history of osteoarthritis					
FSH945	Sibling history of osteogenesis imperfecta					
FSH946	Sibling history of osteomyelitis					
FSH947	Sibling history of osteoporosis					
FSH948	Sibling history of polymyalgia rheumatica					
FSH949	Sibling history of rheumatoid arthritis					
FSH950	Sibling history of rotator cuff injury					
FSH951	Sibling history of sacroiliitis					
FSH952	Sibling history of septic arthritis					
FSH953	Sibling history of spinal stenosis					
FSH954	Sibling history of spondylolisthesis					
FSH955	Sibling history of tendonitis					
FSH956	Sibling history of neurologic disorder					
FSH957	Sibling history of Alzheimer''s disease					
FSH958	Sibling history of aneurysm					
FSH959	Sibling history of aphasia					
FSH960	Sibling history of apnea					
FSH961	Sibling history of Autism					
FSH962	Sibling history of central nervous system toxoplasmosis					
FSH963	Sibling history of cysticercosis					
FSH964	Sibling history of hemorrhagic cerebral vascular accident					
FSH965	Sibling history of ischemic cerebral vascular accident					
FSH966	Sibling history of dementia					
FSH967	Sibling history of dysphasia					
FSH968	Sibling history of Epilepsy					
FSH969	Sibling history of intracranial hemorrhage at birth					
FSH970	Sibling history of intracranial hemorrhage secondary to trauma					
FSH971	Sibling history of spontaneous intracranial hemorrhage					
FSH972	Sibling history of meningitis					
FSH973	Sibling history of bacterial meningitis					
FSH974	Sibling history of viral meningitis					
FSH975	Sibling history of mental retardation					
FSH976	Sibling history of migraine headaches					
FSH977	Sibling history of multi-infarct dementia					
FSH978	Sibling history of multiple sclerosis					
FSH979	Sibling history of myasthenia gravis					
FSH980	Sibling history of organic brain syndrome					
FSH981	Sibling history of paraplegia					
FSH982	Sibling history of Parkinson''s disease					
FSH983	Sibling history of peripheral neuropathy					
FSH984	Sibling history of Polio					
FSH985	Sibling history of pseudotumor cerebri					
FSH986	Sibling history of quadriplegia					
FSH987	Sibling history of generalized seizures					
FSH988	Sibling history of partial-complex seizures					
FSH989	Sibling history of febrile seizures					
FSH990	Sibling history of post-traumatic seizures					
FSH991	Sibling history of sleep apnea					
FSH992	Sibling history of spinal cord injury					
FSH993	Sibling history of spinal stenosis					
FSH994	Sibling history of transient ischemic attack					
FSH995	Sibling history of tremors					
FSH996	Sibling history of vertigo					
FSH997	Sibling history of VP shunt					
FSH998	Sibling history of obesity					
FSH999	Sibling history of pulmonary disease					
FSH1000	Sibling history of adult respiratory distress syndrome					
FSH1001	Sibling history of aspiration					
FSH1002	Sibling history of asthma					
FSH1003	Sibling history of chronic obstructive pulmonary disease					
FSH1004	Sibling history of chronic bronchitis					
FSH1005	Sibling history of emphysema					
FSH1006	Sibling history of pleural effusion					
FSH1007	Sibling history of pneumocystosis					
FSH1008	Sibling history of pneumonia					
FSH1009	Sibling history of pulmonary embolism					
FSH1010	Sibling history of pulmonary fibrosis					
FSH1011	Sibling history of pulmonary hypertension					
FSH1012	Sibling history of tuberculosis treated					
FSH1013	Sibling history of tuberculosis  currently under treatment					
FSH1014	Sibling history of tuberculosis untreated					
FSH1015	Sibling history of renal disease					
FSH1016	Sibling history of end stage renal disease					
FSH1017	Sibling history of glomerulonephritis					
FSH1018	Sibling history of horseshoe kidney					
FSH1019	Sibling history of insufficiency					
FSH1020	Sibling history of kidney stone(s)					
FSH1021	Sibling history of nephrotic syndrome					
FSH1022	Sibling history of polycystic kidney					
FSH1023	Sibling history of failure on hemodialysis					
FSH1024	Sibling history of failure on peritoneal dialysis					
FSH1025	Sibling history of sexually transmitted disease					
FSH1026	Sibling history of chlamydia					
FSH1027	Sibling history of gonorrhea					
FSH1028	Sibling history of human papillomavirus					
FSH1029	Sibling history of pelvic inflammatory disease					
FSH1030	Sibling history of trichomonas					
FSH1031	Sibling history of tubo-ovarian abscess					
FSH1032	Sibling history of syphilis					
FSH1033	Sibling history of skin disease					
FSH1034	Sibling history of acne vulgaris					
FSH1035	Sibling history of atopic dermatitis					
FSH1036	Sibling history of birthmarks					
FSH1037	Sibling history of superficial burns					
FSH1038	Sibling history of partial thickness burns					
FSH1039	Sibling history of full thickness burns					
FSH1040	Sibling history of melanoma					
FSH1041	Sibling history of basilar cell carcinoma					
FSH1042	Sibling history of squamous cell carcinoma					
FSH1043	Sibling history of carbuncles					
FSH1044	Sibling history of ectodermal dysplasia					
FSH1045	Sibling history of eczema					
FSH1046	Sibling history of epidermolysis bullosa					
FSH1047	Sibling history of furnuncles					
FSH1048	Sibling history of hidradenitis suppurativa					
FSH1049	Sibling history of ichthyosi					
FSH1050	Sibling history of impetigo					
FSH1051	Sibling history of keratosis pilaris					
FSH1052	Sibling history of leprosy					
FSH1053	Sibling history of molluscum contagiosum					
FSH1054	Sibling history of pemphigus vulgaris					
FSH1055	Sibling history of pityriasis rosea					
FSH1056	Sibling history of pityriasis veriscolor					
FSH1057	Sibling history of poison ivy					
FSH1058	Sibling history of poison oak					
FSH1059	Sibling history of poison sumac					
FSH1060	Sibling history of polymorphous light eruption					
FSH1061	Sibling history of pressure ulcers					
FSH1062	Sibling history of psoriasis					
FSH1063	Sibling history of rosacea					
FSH1064	Sibling history of rubella					
FSH1065	Sibling history of rubeola					
FSH1066	Sibling history of scabies					
FSH1067	Sibling history of scleroderma					
FSH1068	Sibling history of shingles					
FSH1069	Sibling history of tinea capitus					
FSH1070	Sibling history of tinea cruris					
FSH1071	Sibling history of tinea corporis					
FSH1072	Sibling history of tinea pedis					
FSH1073	Sibling history of vitiligo					
FSH1074	Sibling history of vasular disease					
FSH1075	Sibling history of abdominal aortic aneurysm					
FSH1076	Sibling history of carotid plaques					
FSH1077	Sibling history of carotid stenosis					
FSH1078	Sibling history of claudication					
FSH1079	Sibling history of deep vein thrombosis					
FSH1080	Sibling history of phlebitis					
FSH1081	Sibling history of peripheral vascular disease					
FSH1082	Sibling history of thoracic aorta dissection					
FSH1083	Sibling history of varicose leg ulcers					
FSH1084	Offspring history of angina					
FSH1085	Offspring history of cardiac arrest					
FSH1086	Offspring history of coronary artery disease					
FSH1087	Offspring history of cardiomyopathy					
FSH1088	Offspring history of carotid plaques					
FSH1089	 Offspring history of congestive heart failure					
FSH1090	Offspring history of hypotension					
FSH1091	Offspring history of myocardial infarction					
FSH1092	Offspring history of Rheumatic heart disease					
FSH1093	Offspring history of thoracoabdominal aneurysm					
FSH1094	Offspring history of arrhythmia					
FSH1095	Offspring history of unspecified arrhythmia					
FSH1096	Offspring history of arrhythmia, atrial fibrillation					
FSH1097	Offspring history of arrhythmia, premature ventricular contractions					
FSH1098	Offspring history of arrhythmia, supraventricular tachycardia					
FSH1099	Offspring history of arrhythmia, ventricular tachycardia					
FSH1100	Offspring history of arrhythmia, Wolf-Parkinson-White					
FSH1101	Offspring history of OtherOffspring history of other arrhythmia					
FSH1102	Offspring history of Valvular heart disease					
FSH1103	Offspring history of unspecified valvular heart disease					
FSH1104	Offspring history of valvular heart disease mitral valve prolapse					
FSH1105	Offspring history of valvular heart disease, mitral valve regurgitation					
FSH1106	Offspring history of valvular heart disease, aortic stenosis					
FSH1107	Offspring history of valvular heart disease, aortic regurgitation					
FSH1108	Offspring history of valvular heart disease, tricuspid regurgitation					
FSH1109	Offspring history of angioplasty					
FSH1110	Offspring history of  Stent					
FSH1111	Offspring history of Pacemaker					
FSH1112	Offspring history of AICD					
FSH1113	Offspring history of collagen vascular disease					
FSH1114	Offspring history of Lupus					
FSH1115	Offspring history of Discoid (cutaneous)					
FSH1116	Offspring history of Discoid (systemic)					
FSH1117	Offspring history of Scleroderma					
FSH1118	Offspring history of Polymyositis					
FSH1119	Offspring history of Dermatomyositis					
FSH1120	Offspring history of connective tissue disease					
FSH1121	Offspring history of Marfan''s					
FSH1122	Offspring history of Ehlers Danlos					
FSH1123	Offspring history of diabetes					
FSH1124	Offspring history of diabetes Type I					
FSH1125	Offspring history of diabetes Type II					
FSH1126	Offspring history of diabetes diet controlled					
FSH1127	Offspring history of diabetes on insulin					
FSH1128	Offspring history of diabetes not currently on treatment					
FSH1129	Offspring history of diabetes with neuropathy					
FSH1130	Offspring history of diabetes noncompliant with treatment regime					
FSH1131	Offspring history of diabetes hypoglycemia					
FSH1132	Offspring history of blindness					
FSH1133	Offspring history of cytomegalovirus retinitis					
FSH1134	Offspring history of corneal abrasion					
FSH1135	Offspring history of deafness					
FSH1136	Offspring history of glaucoma					
FSH1137	Offspring history of labyrinthitis					
FSH1138	Offspring history of otitis externa					
FSH1139	Offspring history of otitis media					
FSH1140	Offspring history of strep pharyngitis					
FSH1141	Offspring history of temporomandibular joint pain					
FSH1142	Offspring history of tinnitus					
FSH1143	Offspring history of tonsillitis					
FSH1144	Offspring history of endocrine disease					
FSH1145	Offspring history of pituitary disorder					
FSH1146	Offspring history of hypothyroidism					
FSH1147	Offspring history of hyperthyroidism					
FSH1148	Offspring history of hypoparathyroidism					
FSH1149	Offspring history of hyperparathyroidism					
FSH1150	Offspring history of hypoadrenalism (Addison''s)					
FSH1151	Offspring history of hyperadrenalism (Cushing''s)					
FSH1152	Offspring history of pheochromocytoma					
FSH1153	Offspring history of carcinoid					
FSH1154	Offspring history of gastrointestinal disease					
FSH1155	Offspring history of bowel obstruction					
FSH1156	Offspring history of cirrhosis					
FSH1157	Offspring history of diverticulosis					
FSH1158	Offspring history of diverticulitis					
FSH1159	Offspring history of esophageal stricture					
FSH1160	Offspring history of gallstones					
FSH1161	Offspring history of gastritis					
FSH1162	Offspring history of hernia					
FSH1163	Offspring history of hiatal hernia					
FSH1164	Offspring history of upper gastrointestinal bleed					
FSH1165	Offspring history of lower gastrointestinal bleed					
FSH1166	Offspring history of esophageal varices					
FSH1167	Offspring history of hemorrhoids					
FSH1168	Offspring history of gastroesophageal reflux disease					
FSH1169	Offspring history of irritable bowel syndrome					
FSH1170	Offspring history of inflammatory bowel disease: Crohn''s					
FSH1171	Offspring history of inflammatory bowel disease: ulcerative colitis					
FSH1172	Offspring history of pancreatitis					
FSH1173	Offspring history of peptic ulcer disease					
FSH1174	Offspring history of volvulus					
FSH1175	Offspring history of colitis					
FSH1176	Offspring history of gastroparesis					
FSH1177	Offspring history of malabsorption					
FSH1178	Offspring history of Hepatitis A					
FSH1179	Offspring history of Hepatitis B					
FSH1180	Offspring history of Hepatitis C					
FSH1181	Offspring history of alcoholic hepatitis					
FSH1182	Offspring history of Hepatitis type unknown					
FSH1183	Offspring history of gentiurinary disease					
FSH1184	Offspring history of kidney stones					
FSH1185	Offspring history of urinary tract infection					
FSH1186	Offspring history of pyelonephritis					
FSH1187	Offspring history of gynecologic disease					
FSH1188	Offspring history of dysfunctional uterine bleeding					
FSH1189	Offspring history of ectopic pregnancy					
FSH1190	Offspring history of endometriosis					
FSH1191	Offspring history of infertility					
FSH1192	Offspring history of ovarian cysts					
FSH1193	Offspring history of ovarian torsion					
FSH1194	Offspring history of pelvic inflammatory disease					
FSH1195	Offspring history of polycystic ovary disease					
FSH1196	Offspring history of post partum hemorrhage					
FSH1197	Offspring history of uterine fibroid					
FSH1198	Offspring history of Gravida:					
FSH1199	Offspring history of Para:					
FSH1200	Offspring history of Term births:					
FSH1201	Offspring history of Premature births:					
FSH1202	Offspring history of Abortions:					
FSH1203	Offspring history of Living:					
FSH1204	Offspring history of hematology disorder					
FSH1205	Offspring history of aplastic anemia					
FSH1206	Offspring history of hemolytic anemia					
FSH1207	Offspring history of iron deficiency anemia					
FSH1208	Offspring history of pernicious anemia					
FSH1209	Offspring history of Sickle cell: sickle beta thalassemia					
FSH1210	Offspring history of sickle cell trait					
FSH1211	Offspring history of sickle cell C disease					
FSH1212	Offspring history of sickle cell SS					
FSH1213	Offspring history of hemophilia A (classic)					
FSH1214	Offspring history of hemophilia B (Christmas Disease)					
FSH1215	Offspring history of Henoch-Schonlein purpura					
FSH1216	Offspring history of idiopathic thrombocytopenic purpura					
FSH1217	Offspring history of HIV					
FSH1218	Offspring history of AIDS defining illness					
FSH1219	Offspring history of upper respiratory candidiasis					
FSH1220	Offspring history of pneumocystis pneumonia					
FSH1221	Offspring history of cysticercosis					
FSH1222	Offspring history of Kaposi''s					
FSH1223	Offspring history of central nervous system toxoplasmosis					
FSH1224	Offspring history of cytomegalovirus retinitis					
FSH1225	Offspring history of progressive multifocal leukoencephalopathy					
FSH1226	Offspring history of hyperlipidemia					
FSH1227	Offspring history of high cholesterol					
FSH1228	Offspring history of high triglycerides					
FSH1229	Offspring history of hypertension					
FSH1230	Offspring history of infectious disease					
FSH1231	Offspring history of herpes simplex					
FSH1232	Offspring history of herpes zoster					
FSH1233	Offspring history of Lyme''s disease					
FSH1234	Offspring history of methicillin resistant staphylococcus aureus					
FSH1235	Offspring history of mononucleosis					
FSH1236	Offspring history of tuberculosis					
FSH1237	Offspring history of vancomycin resistance enterococci					
FSH1238	Offspring history of clostridium difficile					
FSH1239	Offspring history of helicobacter pylori					
FSH1240	Offspring history of malignancy					
FSH1241	Offspring history of malignancy - primary site adrenal					
FSH1242	Offspring history of malignancy - primary site bone					
FSH1243	Offspring history of malignancy - primary site brain					
FSH1244	Offspring history of malignancy - primary site breast					
FSH1245	Offspring history of malignancy - primary site cervical					
FSH1246	Offspring history of malignancy - primary site colon					
FSH1247	Offspring history of malignancy - primary site esophagus					
FSH1248	Offspring history of malignancy - primary site gallbladder					
FSH1249	Offspring history of malignancy - primary site gastric					
FSH1250	 Offspring history of malignancy - gastrointestinal					
FSH1251	Offspring history of malignancy - primary site head and neck					
FSH1252	Offspring history of malignancy - primary site kidney					
FSH1253	Offspring history of malignancy - primary site laryngeal					
FSH1254	Offspring history of malignancy - primary site liver					
FSH1255	Offspring history of malignancy - primary site lung					
FSH1256	Offspring history of malignancy - primary site melanoma					
FSH1257	Offspring history of malignancy - primary site nose					
FSH1258	Offspring history of malignancy - primary site oropharyngeal					
FSH1259	Offspring history of malignancy - primary site ovarian					
FSH1260	Offspring history of malignancy - primary site pancreas					
FSH1261	Offspring history of malignancy - primary site prostate					
FSH1262	Offspring history of malignancy - primary site rectal					
FSH1263	Offspring history of malignancy - primary site renal					
FSH1264	Offspring history of malignancy - primary site skin					
FSH1265	Offspring history of malignancy - primary site spine					
FSH1266	Offspring history of malignancy - primary site testicle					
FSH1267	Offspring history of malignancy - primary site uterus					
FSH1268	Offspring history of acute lymphoblastic leukemia					
FSH1269	Offspring history of acute myeloid leukemia					
FSH1270	Offspring history of chronic lymphocytic leukemia					
FSH1271	Offspring history of chronic myelogenous leukemia					
FSH1272	Offspring history of lymphoma					
FSH1273	Offspring history of melanoma					
FSH1274	Offspring history of multiple myeloma					
FSH1275	Offspring history of sarcoma					
FSH1276	Offspring history of carcinoid					
FSH1277	Offspring history of Kaposi''s sarcoma					
FSH1278	Offspring history of musculoskeletal disorder					
FSH1279	Offspring history of ankylosing spondylitis					
FSH1280	Offspring history of chronic back pain					
FSH1281	Offspring history of bursitis					
FSH1282	Offspring history of carpal tunnel					
FSH1283	Offspring history of fibromyalgia					
FSH1284	Offspring history of gout					
FSH1285	Offspring history of muscular dystrophy					
FSH1286	Offspring history of osteoarthritis					
FSH1287	Offspring history of osteogenesis imperfecta					
FSH1288	Offspring history of osteomyelitis					
FSH1289	Offspring history of osteoporosis					
FSH1290	Offspring history of polymyalgia rheumatica					
FSH1291	Offspring history of rheumatoid arthritis					
FSH1292	Offspring history of rotator cuff injury					
FSH1293	Offspring history of sacroiliitis					
FSH1294	Offspring history of septic arthritis					
FSH1295	Offspring history of spinal stenosis					
FSH1296	Offspring history of spondylolisthesis					
FSH1297	Offspring history of tendonitis					
FSH1298	Offspring history of neurologic disorder					
FSH1299	Offspring history of Alzheimer''s disease					
FSH1300	Offspring history of aneurysm					
FSH1301	Offspring history of aphasia					
FSH1302	Offspring history of apnea					
FSH1303	Offspring history of Autism					
FSH1304	Offspring history of central nervous system toxoplasmosis					
FSH1305	Offspring history of cysticercosis					
FSH1306	Offspring history of hemorrhagic cerebral vascular accident					
FSH1307	Offspring history of ischemic cerebral vascular accident					
FSH1308	Offspring history of dementia					
FSH1309	Offspring history of dysphasia					
FSH1310	Offspring history of Epilepsy					
FSH1311	Offspring history of intracranial hemorrhage at birth					
FSH1312	Offspring history of intracranial hemorrhage secondary to trauma					
FSH1313	Offspring history of spontaneous intracranial hemorrhage					
FSH1314	Offspring history of meningitis					
FSH1315	Offspring history of bacterial meningitis					
FSH1316	Offspring history of viral meningitis					
FSH1317	Offspring history of mental retardation					
FSH1318	Offspring history of migraine headaches					
FSH1319	Offspring history of multi-infarct dementia					
FSH1320	Offspring history of multiple sclerosis					
FSH1321	Offspring history of myasthenia gravis					
FSH1322	Offspring history of organic brain syndrome					
FSH1323	Offspring history of paraplegia					
FSH1324	Offspring history of Parkinson''s disease					
FSH1325	Offspring history of peripheral neuropathy					
FSH1326	Offspring history of Polio					
FSH1327	Offspring history of pseudotumor cerebri					
FSH1328	Offspring history of quadriplegia					
FSH1329	Offspring history of generalized seizures					
FSH1330	Offspring history of partial-complex seizures					
FSH1331	Offspring history of febrile seizures					
FSH1332	Offspring history of post-traumatic seizures					
FSH1333	Offspring history of sleep apnea					
FSH1334	Offspring history of spinal cord injury					
FSH1335	Offspring history of spinal stenosis					
FSH1336	Offspring history of transient ischemic attack					
FSH1337	Offspring history of tremors					
FSH1338	Offspring history of vertigo					
FSH1339	Offspring history of VP shunt					
FSH1340	Offspring history of obesity					
FSH1341	Offspring history of pulmonary disease					
FSH1342	Offspring history of adult respiratory distress syndrome					
FSH1343	Offspring history of aspiration					
FSH1344	Offspring history of asthma					
FSH1345	Offspring history of chronic obstructive pulmonary disease					
FSH1346	Offspring history of chronic bronchitis					
FSH1347	Offspring history of emphysema					
FSH1348	Offspring history of pleural effusion					
FSH1349	Offspring history of pneumocystosis					
FSH1350	Offspring history of pneumonia					
FSH1351	Offspring history of pulmonary embolism					
FSH1352	Offspring history of pulmonary fibrosis					
FSH1353	Offspring history of pulmonary hypertension					
FSH1354	Offspring history of tuberculosis treated					
FSH1355	Offspring history of tuberculosis  currently under treatment					
FSH1356	Offspring history of tuberculosis untreated					
FSH1357	Offspring history of renal disease					
FSH1358	Offspring history of end stage renal disease					
FSH1359	Offspring history of glomerulonephritis					
FSH1360	Offspring history of horseshoe kidney					
FSH1361	Offspring history of insufficiency					
FSH1362	Offspring history of kidney stone(s)					
FSH1363	Offspring history of nephrotic syndrome					
FSH1364	Offspring history of polycystic kidney					
FSH1365	Offspring history of failure on hemodialysis					
FSH1366	Offspring history of failure on peritoneal dialysis					
FSH1367	Offspring history of sexually transmitted disease					
FSH1368	Offspring history of chlamydia					
FSH1369	Offspring history of gonorrhea					
FSH1370	Offspring history of human papillomavirus					
FSH1371	Offspring history of pelvic inflammatory disease					
FSH1372	Offspring history of trichomonas					
FSH1373	Offspring history of tubo-ovarian abscess					
FSH1374	Offspring history of syphilis					
FSH1375	Offspring history of skin disease					
FSH1376	Offspring history of acne vulgaris					
FSH1377	Offspring history of atopic dermatitis					
FSH1378	Offspring history of birthmarks					
FSH1379	Offspring history of superficial burns					
FSH1380	Offspring history of partial thickness burns					
FSH1381	Offspring history of full thickness burns					
FSH1382	Offspring history of melanoma					
FSH1383	Offspring history of basilar cell carcinoma					
FSH1384	Offspring history of squamous cell carcinoma					
FSH1385	Offspring history of carbuncles					
FSH1386	Offspring history of ectodermal dysplasia					
FSH1387	Offspring history of eczema					
FSH1388	Offspring history of epidermolysis bullosa					
FSH1389	Offspring history of furnuncles					
FSH1390	Offspring history of hidradenitis suppurativa					
FSH1391	Offspring history of ichthyosi					
FSH1392	Offspring history of impetigo					
FSH1393	Offspring history of keratosis pilaris					
FSH1394	Offspring history of leprosy					
FSH1395	Offspring history of molluscum contagiosum					
FSH1396	Offspring history of pemphigus vulgaris					
FSH1397	Offspring history of pityriasis rosea					
FSH1398	Offspring history of pityriasis veriscolor					
FSH1399	Offspring history of poison ivy					
FSH1400	Offspring history of poison oak					
FSH1401	Offspring history of poison sumac					
FSH1402	Offspring history of polymorphous light eruption					
FSH1403	Offspring history of pressure ulcers					
FSH1404	Offspring history of psoriasis					
FSH1405	Offspring history of rosacea					
FSH1406	Offspring history of rubella					
FSH1407	Offspring history of rubeola					
FSH1408	Offspring history of scabies					
FSH1409	Offspring history of scleroderma					
FSH1410	Offspring history of shingles					
FSH1411	Offspring history of tinea capitus					
FSH1412	Offspring history of tinea cruris					
FSH1413	Offspring history of tinea corporis					
FSH1414	Offspring history of tinea pedis					
FSH1415	Offspring history of vitiligo					
FSH1416	Offspring history of vasular disease					
FSH1417	Offspring history of abdominal aortic aneurysm					
FSH1418	Offspring history of carotid plaques					
FSH1419	Offspring history of carotid stenosis					
FSH1420	Offspring history of claudication					
FSH1421	Offspring history of deep vein thrombosis					
FSH1422	Offspring history of phlebitis					
FSH1423	Offspring history of peripheral vascular disease					
FSH1424	Offspring history of thoracic aorta dissection					
FSH1425	Offspring history of varicose leg ulcers					
FSH1427	Heavy tobacco smoker					
FSH1428	Light tobacco smoker					
FSH1429	Smoker - current status uknown					
FSH1430	Current drug history last used					
FSH1435	Mother - history of					
FSH1436	Father- history of					
FSH1437	Maternal grandmother- history of					
FSH1438	Maternal grandfather- history of					
FSH1439	Paternal grandmother- history of					
FSH1440	Paternal grandfather- history of					
FSH1441	Brother- history of					
FSH1442	Sister- history of					
FSH1443	Son- history of					
FSH1444	Daughter- history of					
FSH1445	Other relative- history of					
RNP347	DTaP Site					
RNP348	DTaP Lot Number					
RNP349	DTaP Expiration Date					
RNP350	DTaP Manufacturer Name					
RNP351	DTaP vaccination Notes					
RNP352	Tdap vaccination					
RNP353	Tdap Administered amount					
RNP354	Tdap Administered units					
RNP355	Tdap Route					
RNP356	Tdap Site					
RNP357	Tdap Lot Number					
RNP358	Tdap Expiration Date					
RNP359	Tdap Manufacturer Name					
RNP360	Tdap vaccination notes					
RNP361	Td vaccination					
RNP362	Td Administered amount					
RNP363	Td Administered units					
RNP364	TdRoute					
RNP365	Td Site					
RNP366	Td Lot Number					
RNP367	Td Expiration Date					
RNP368	Td Manufacturer Name					
RNP369	Td vaccination notes					
RNP370	Hepatitis A vaccination					
RNP371	Hepatitis A Administered amount					
RNP372	Hepatitis A Administered units					
RNP373	Hepatitis A Route					
RNP374	Hepatitis A Site					
RNP375	Hepatitis A Lot Number					
RNP376	Hepatitis A Expiration Date					
RNP377	Hepatitis A Manufacturer Name					
RNP378	Hepatitis A notes					
RNP379	Hepatitis B  vaccination					
RNP380	Hepatitis B Administered amount					
RNP381	Hepatitis B Administered units					
RNP382	Hepatitis B Route					
RNP383	Hepatitis B Site					
RNP384	Hepatitis B Lot Number					
RNP385	Hepatitis B Expiration Date					
RNP386	Hepatitis B Manufacturer Name					
RNP387	Hepatitis b notes					
RNP388	Hib vaccination					
RNP389	Hib Administered amount					
RNP390	Hib Administered units					
RNP391	Hib Route					
RNP392	Hib Site					
RNP393	Hib Lot Number					
RNP394	Hib Expiration Date					
RNP395	Hib Manufacturer Name					
RNP396	Hib notes					
RNP397	HPV vaccination					
RNP398	HPV Administered amount					
RNP399	HPV Administered units					
RNP400	HPV Route					
RNP401	HPV Site					
RNP402	HPV Lot Number					
RNP403	HPV Expiration Date					
RNP404	HPV Manufacturer Name					
RNP405	HPV notes					
RNP406	Influenza vaccination					
RNP407	Influenza Administered amount					
RNP408	Influenza Administered units					
RNP409	Influenza Route					
RNP410	Influenza Site					
RNP411	Influenza  Lot Number					
RNP412	Influenza Expiration Date					
RNP413	Influenza Manufacturer Name					
RNP414	Influenza vaccination notes					
RNP415	MCV vaccination					
RNP416	MCV Administered amount					
RNP417	MCV Administered units					
RNP418	MCV Route					
RNP419	MCV Site					
RNP420	 MCV Lot Number					
RNP421	MCV Expiration Date					
RNP422	MCV Manufacturer Name					
RNP423	Meningococcal conjugate vaccine notes					
RNP424	MMR vaccination					
RNP425	MMR Administered amount					
RNP426	MMR Administered units					
RNP427	MMR Route					
RNP428	MMR Site					
RNP429	MMR Lot Number					
RNP430	MMR Expiration Date					
RNP431	MMR Manufacturer Name					
RNP432	Measles, mumps, rubella vaccination notes					
RNP433	PCV vaccination					
RNP434	PCV Administered amount					
RNP435	PCV Administered units					
RNP436	PCV Route					
RNP437	PCV Site					
RNP438	PCV Lot Number					
RNP439	PCV Expiration Date					
RNP440	PCV Manufacturer Name					
RNP441	Pneumococcal conjugate vaccine notes					
RNP442	Poliomyelitis vaccination					
RNP443	Poliomyelitis Administered amount					
RNP444	Poliomyelitis Administered units					
RNP445	Poliomyelitis Route					
RNP446	Poliomyelitis Site					
RNP447	Poliomyelitis  Lot Number					
RNP448	Poliomyelitis Expiration Date					
RNP449	Poliomyelitis Manufacturer Name					
RNP450	Poliomyelitis vaccine notes					
RNP451	Rotavirus  vaccination					
RNP452	Rotavirus Administered amount					
RNP453	Rotavirus Administered units					
RNP454	Rotavirus Route					
RNP455	Rotavirus Site					
RNP456	Rotavirus Lot Number					
RNP457	Rotavirus Expiration Date					
RNP458	Rotavirus Manufacturer Name					
RNP459	Rotavirus vaccine notes					
RNP460	Varicella vaccination					
RNP461	Varicella Administered amount					
RNP462	Varicella Administered units					
RNP463	Varicella Route					
RNP464	Varicella Site					
RNP465	Varicella  Lot Number					
RNP466	Varicella Expiration Date					
RNP467	Varicella Manufacturer Name					
RNP468	Varicella vaccination notes					
RNP469	Other vaccination					
RNP470	Other vaccination name					
RNP471	Other vaccinationAdministered amount					
RNP472	Other vaccination Administered units					
RNP473	Other vaccination Route					
RNP474	Other vaccination Site					
RNP475	Other vaccination Lot Number					
RNP476	Other vaccinationExpiration Date					
RNP477	Other vaccination Manufacturer Name					
RNP478	Other vaccination notes					
_01pp	Presenting Problems - lynx					
DN98	The patient will be discharged					
DN99	The patient will follow up with primary care physician					
DN100	The patient will be admitted to the hospital					
DN101	The patient will be admitted to a medical floor					
DN102	The patient requires telemetry observation, the patient will be admitted to telemetry unit					
DN103	The patient requires intensive care, and will be placed in the intensive care unit					
DN104	The patient requires specific pediatric care, and will be admitted to pediatrics					
DN105	due to needing cath lab workup					
DN106	due to needing psychiatric treatment					
DN107	due to needing trauma specialty					
DN108	due to needing pediatric specialty					
DN109	due to availability of specialty care					
DN110	back to a nursing home for treatment					
DN111	placed for nursing home					
DN112	The patient requires a transfer and will be transferred					
DN113	Refusal of treatment by patient (situation)					
DN114	Patient noncompliance - general (situation)					
DN115	Medication refused (situation)					
DN116	Medical Reason for refusal Medical Contraindication (Finding)					
DN117	Medical Reason for refusal Warfarin therapy started (regime/therapy)					
DN118	Prohylaxis Devices  Venous Foot Pump, Device					
DN119	Prohylaxis Devices Intermittent pneumatic compression stockings (physical object)					
DN120	Prohylaxis Devices Antithromboembolic stockings (physical object)					
DN121	Refusal of treatment by patient (Specific for Prophylactic Device)					
DN122	Patient noncompliance (Specific for Prophylactic Device)					
DN123	Cathflo Activase (Alteplase)Refusal of treatment by patient (situation)					
DN124	Cathflo Activase (Alteplase) Patient noncompliance - general (situation)					
DN125	Cathflo Activase (Alteplase) Medication refused (situation)					
DN126	Cathflo Activase (Alteplase) Medical Contraindication (Finding)					
DN127	Cathflo Activase (Alteplase) Warfarin therapy started (regime/therapy)					
DN128	TNKase (tenecteplase) Refusal of treatment by patient (situation)					
DN129	TNKase (tenecteplase) Patient noncompliance - general (situation)					
DN130	TNKase (tenecteplase) Medication refused (situation)					
DN131	TNKase (tenecteplase) Medical Contraindication (Finding)					
DN132	TNKase (tenecteplase) Warfarin therapy started (regime/therapy)					
DN133	Retavase (Reteplase)Refusal of treatment by patient (situation)					
DN134	Retavase (Reteplase)) Patient noncompliance - general (situation)					
DN135	Retavase (Reteplase)) Medication refused (situation)					
DN136	Retavase (Reteplase) Medical Contraindication (Finding)					
DN137	Retavase (Reteplase) Warfarin therapy started (regime/therapy)					
DN138	Venous Foot Pump Refusal of treatment by patient (situation)					
DN139	Venous Foot Pump Patient noncompliance - general (situation)					
DN140	Venous Foot Pump Procedure not wanted (situation)					
DN141	Intermittent pneumatic compression stockings Refusal of treatment by patient (situation)					
DN142	Intermittent pneumatic compression stockings Patient noncompliance - general (situation)					
DN143	Intermittent pneumatic compression stockings Procedure not wanted (situation)					
DN144	Antithromboembolic stockings Refusal of treatment by patient (situation)					
DN145	Antithromboembolic stockings Patient noncompliance - general (situation)					
DN146	Antithromboembolic stockings Procedure not wanted (situation)					
RNP479	Date/ time DTaP vaccination					
RNP480	Date/ time Tdap vaccination -					
RNP481	Date/ time Td vaccination					
RNP482	Date/ time Hepatitis A -					
RNP483	Date/ time Hepatitis B  vaccination					
RNP484	Date/ time Hib -					
RNP485	Date/ time HPV vaccination					
RNP486	Date/ time Influenza vaccination -					
RNP487	Date/ time MCV vaccination					
RNP488	Date/ time  MMR Measles, mumps, rubella vaccination -					
RNP489	Date/ time PCV vaccination					
RNP490	Date/ time Poliomyelitis vaccine -					
RNP491	Date/ time Rotavirus  vaccination					
RNP492	Date/ time Varicella vaccination -					
RNP493	Date/ time Other vaccination					
RNP494	Date/ time rabies vaccination					
RNP495	rabies vaccination					
RNP496	rabies Administered amount					
RNP497	rabies Administered units					
RNP498	rabies Route					
RNP499	rabies Site					
RNP500	rabies Lot Number					
RNP501	rabies Expiration Date					
RNP502	rabies Manufacturer Name					
RNP503	rabies vaccination Notes					
DN147	preliminary cause of death					
RNP504	VIS information sheet given 					
RNP505	VIS information sheet version number 					
RNP506	ambulance arrival time 					
RNP507	ambulance off load time 					
CC1	Evaluated for acute rehab placement					
CC2	rehab Placement arranged at					
CC3	rehabe placement Notes:					
CC4	Patient evaluated to determine if Adult Protective Services needs to be notified.					
CC5	Adult Protective Service notified					
CC6	Adult Protective Service was not notified					
CC7	Adult Protective Services Notes:					
CC8	Patient evaluated to determine if Child Protective Services needs to be notified.					
CC9	Child Protective Service notified					
CC10	Child Protective Service was not notified					
CC11	DCFS Notes:					
CC12	Patient evaluated for placement in the ED to Home Program					
CC13	Patient placed into the ED to Home Program					
CC14	Patient was not placed into the ED to Home Program					
CC15	home program Notes:					
CC16	Geriatric assessment completed					
CC17	Geriatric assessment notes					
CC18	Patient evaluated for group home placement					
CC19	group homePlacement arranged at					
CC20	group homeNotes					
CC21	Patient assessed for need of  home health care					
CC22	Home Health Care arranged with					
CC23	home helath careNotes					
CC24	Patient evaluated for being able to go home with family					
CC25	Patient to go home with family					
CC26	Patient not able to be cared for at home					
CC27	home with family Notes:					
CC28	Patient evaluated for skilled care placement					
CC29	skilled care Placement arranged at					
CC30	skilled care placement Notes					
CC31	Patient evaluated for referral to the wound care clinic					
CC32	Patient referred to the wound care clinic					
CC33	Patient was not referred to the wound care clinic					
CC34	wound care clinic Notes:					
CC35	Patient to be discharged, no needs identified by Care coordinator.					
CC36	Discharge to home with DME set up					
CC37	The patient will be discharged to home with home health care set up.					
CC38	Patient cleared for observation admission					
CC39	obs admission to 					
CC40	Patient cleared for inpatient admission					
CC41	inpatient admission to 					
CC42	The patient will be transfered to a Skilled nursing facility.					
CC43	skilled nursing facitily to					
CC44	The patient will be transfered to another facility					
CC45	care management transefed to 					
CC46	care management Disposition notes:					
CC47	Blood Glucose Monitor needed for home care					
CC48	Arrangements made for blood glucose monitor					
CC49	Bedside Commode needed for home care					
CC50	Arrangements made for bedside commode					
CC51	Cane needed for home care					
CC52	Arrangements made for a cane					
CC53	Front wheel walker needed for home care					
CC54	Arrangements made for a cane					
CC55	Oxygen needed for home care					
CC56	Arrangements made for home oxygen.					
CC57	SVN machine needed for home care					
CC58	Arrangements made for a SVN machine					
CC59	Wheelchair needed for home care					
CC60	Arrangements made for a wheelchair					
CC61	Other home care equipment needed include:					
CC62	Equipment needs  notes:					
CC63	Patient requires ALS transport					
CC64	ALS transport and Oxygen needed					
CC65	ALS transport and Oxygen not needed					
CC66	Patient requires BLS transport					
CC67	BLS transport and Oxygen needed					
CC68	BLS transport and Oxygen not needed					
CC69	Patient may be transported by stretcher van					
CC70	stretcher van and Oxygen needed					
CC71	stretcher van andOxygen not needed					
CC72	Patient may be transported by taxi					
CC73	Patient may be transported by bus					
CC74	care management Transportation notes:					
RNP512	Summary of Care not needed					
RNP513	Yes - Present or past difficulty eating, drinking, or swallowing					
RNP514	No - Present or past difficulty eating, drinking, or swallowing					
RNP515	Yes - History of coughing or choking when eating or drinking					
RNP516	No - History of coughing or choking when eating or drinking					
RNP517	Yes - Past or present modification of food when eating (i.e. mashing, small pieces...)					
RNP518	No - Past or present modification of food when eating (i.e. mashing, small pieces...)					
RNP519	Yes - Recent or recurrent chest infections					
RNP520	No - Recent or recurrent chest infections					
RNP521	Yes -Drooling of food or saliva					
RNP522	No -Drooling of food or saliva					
RNP523	Yes - Slurred speech, gurgle, and moist vocal quality					
RNP524	No - Slurred speech, gurgle, and moist vocal quality					
RNP525	Yes - Weak/absent cough					
RNP526	No - Weak/absent cough					
RNP527	Yes - SOB during or after meals					
RNP528	No - SOB during or after meals					
RNP529	Yes - Requires assistance to maintain upright sitting posture or erect head position					
RNP530	No - Requires assistance to maintain upright sitting posture or erect head position					
RNP531	Yes - Patient interview results in intervention					
RNP532	No - Patient interview results in intervention					
RNP533	Patient made NPO status and swallow evaluation ordered					
RNP534	Primary physician notified					
RNP535	Patient placed on aspiration precautions					
RNP536	Yes - Coughing/clearing throat immediately or delayed					
RNP537	No - Coughing/clearing throat immediately or delayed					
RNP538	Yes - Change in vocal quality or respiratory staus after swallowing					
RNP539	No - Change in vocal quality or respiratory staus after swallowing					
RNP540	Yes -Drooling present during or after sips of water					
RNP541	No -Drooling present during or after sips of water					
RNP542	Yes - Sips of water screening results in intervention					
RNP543	No - Sips of water screening results in intervention					
RNP544	Patient made NPO status and swallow evaluation ordered					
RNP545	Primary physician notified					
RNP546	Patient placed on aspiration precautions					
RNP547	Yes - Coughing/clearing throat immediately or delayed					
RNP548	No - Coughing/clearing throat immediately or delayed					
RNP549	Yes -Change in vocal quality or respiratory staus after swallowing					
RNP550	No -Change in vocal quality or respiratory staus after swallowing					
RNP551	Yes -Drooling present during or after sips of water					
RNP552	No  -Drooling present during or after sips of water					
RNP553	Yes - First meal screening results in intervention					
RNP554	No - First meal screening results in intervention					
RNP555	Patient made NPO status and swallow evaluation ordered					
RNP556	Primary physician notified					
RNP557	Patient placed on aspiration precautions					
RNP558	Independently bathes self completely					
RNP559	Dependent and needs assistance with bathing more than one part of the body					
RNP560	Independently dresses self					
RNP561	Dependent and needs assistance  dressing self					
RNP562	Independently feeds self					
RNP563	Dependent and needs partial or total help with feeding					
RNP564	Independently moves in and out of bed or chair unassisted					
RNP565	Dependent and needs assistance with moving from bed to chair					
RNP566	Independently maintains personal hygiene					
RNP567	Dependent and needs assistance maintaining personal hygiene					
RNP568	Independently exercises complete self control over urination and defecation					
RNP569	Dependent and needs assistance  transferring to the toilet, cleaning self or uses bedpan or commode					
RNP570	Independent with basic home maintenance					
RNP571	Dependent and needs assistance with basic home maintenance					
RNP572	Independent with managing medications					
RNP573	Dependent and needs assistance with managing medications					
RNP574	Independent with shopping					
RNP575	Dependent and needs assistance with shopping					
RNP576	Independent with handling transportation					
RNP577	Dependent and needs assistance with transportation					
RNP578	Independent with managing finances 					
RNP579	Dependent and needs assistance with managing finances					
RNP580	Functional status notes:					
RNP581	Awareness of self, time, place, and situation					
RNP582	Able to immediately recall a word list					
RNP583	Able to accurate put names to objects					
RNP584	Able to concentrate and focus					
RNP585	Able to determine how objects are similar to one another					
RNP586	Able to understand and express speech					
RNP587	Able to understand visual processes and relationships					
RNP588	Able to recall previously presented words after a time delay					
RNP589	Able to immediately recall elements of a story					
RNP590	Able to recall previously presented pictures					
RNP591	Able to recall elements of a previously presented story after a time delay					
RNP592	Able to recall previously presented story elements after cueing					
RNP593	Cognative status notes:					
CC75	cc request - Patient needs evaluation for acute rehab placement					
CC76	cc request - Patient evaluated to determine if Adult Protective Services needs to be notified.					
CC77	cc request - Patient evaluated to determine if Child Protective Services needs to be notified.					
CC78	cc request - Patient needs evaluation for placement in the ED to Home Program					
CC79	cc request - Patient needs geriatric assessment					
CC80	cc request - Patient needs evaluation for group home placement					
CC81	cc request - Patient needs evaluation for need of  home health care					
CC82	cc request - Patient evaluated for being able to go home with family					
CC83	cc request - Patient needs evaluation for skilled care placement					
CC84	cc request - Patient needs evaluation for referral to the wound care clinic					
CC85	cc request - Other reason for request					
CC86	cc request - Reuesting Primary care physician					
CC87	cc request - Requesting Consulting physician 					
CC88	cc request - Other requesting physician					
CC89	cc request - Request Notes					
FSH1446	No significant family history					
FSH1447	current history of amphetamine abuse 					
FSH1448	Uncle-history of					
FSH1449	Aunt-history of					
FSH1450	Non-contributory					
FSH1451	Unknown					
A107	CVA assessment (RN) Onset > Sudden or Gradual > Date and Time of Onset of Symptoms					
A108	CVA assessment (MD)  Onset > Sudden or Gradual > Date and Time of Onset of Symptoms					
RNP631	Blood warmer used					
RNP632	Temperature choices for Blood Warmer					
RNP633	Blood Infusion upon transport					
RNP634	Red Transfer Device					
RNP635	Blue Transfer Device					
MH201	Carbapenem-resistant bacteria carrier (CRE)					
MH202	Meropenem-resistant bacteria carrier 					
MH203	MRSA					
MH204	VRE( Vancomycin Resistant Enterococcus)					
MH205	Alcoholic Former					
MH206	Bladder Spasms					
MH207	Diabetes IDDM > Insulin Pump					
MH208	Bladder  Spasm > Pain Pump (Intrathecal)					
MH209	Intubation- Difficulty					
MH210	Rhabdomysis					
MH211	Throat Cancer					
MH212	LVAD					
DN148	Is Severe Sepsis suspected at this time? Yes					
DN149	Is Severe Sepsis suspected at this time? No					
RNP636	SBAR sent					
RNP637	Patient sent to: Med-tele					
RNP638	Patient sent to: CPC/4H					
RNP639	Patient sent to: Surgical Unit/5H					
RNP640	Patient sent to: ICU					
RNP641	Patient sent to: CTU					
RNP642	Patient sent to: Psychiatry Unit					
RNP643	Patient sent to: Pediatrics Unit					
RNP644	Patient sent to: SPCH/Oncology					
RNP645	Patient sent to: Neuro Unit					
RNP646	Patient sent to: OB					
RNP647	Patient sent to: OR					
RNP648	Patient sent to: Cath lab					
RNP649	Patient sent to: GI Lab					
RNP650	Patient sent to: IR					
RNP651	Patient cleared for swallowing -					
RNP652	Patient cleared for swallowing -					
RNP653	Previous hemorrhagic stroke at any time					
RNP654	CVA in the past 6 months					
RNP655	Intracranial neoplasm					
RNP656	Active bleeding from any site					
RNP657	Suspected aortic dissection					
RNP658	Surgical procedures or other invasive procedures within 3 weeks					
RNP659	History of GI Bleeding					
RNP660	Baseline coagulopathy or thrombocytopenia					
RNP661	Severe arterial hypertension					
RNP662	Currently pregnant					
RNP663	first ten days postpartum					
RNP664	prolonged CPR					
RNP665	major trauma within 4 weeks					
RNP666	known active cavitary lung disease					
RNP667	known allergy to agent					
HP13	TIMI score					
Rneuro427	Paresis of extraocular muscles 					
Rneuro428	Pharyngeal paresis (finding) 					
Rneuro429	Facial hemiparesis (disorder) 					
Rneuro430	Unilateral facial paresis (situation) 					
Rneuro431	Paresis of extraocular muscles (disorder) 					
Rneuro432	Right hemiparesis (disorder) 					
Rneuro433	Left hemiparesis (disorder) 					
Rneuro434	numbness 					
RNP343	DTaP vaccination					
RNP344	DTaP Administered amount					
RNP345	DTaP Administered units					
RNP346	DTaP Route					
T106	Question 1 - No		4RNMilitaryScreeningSMMC1	T106	Question 1 - No	St. Mary's Medical
T107	Question 1 - Yes World War II, 1941-1945					
T109	Question 1 - Yes: Southeast Asia/Viet Nam War 1950-1975					
T108	Question 1 - Yes: South Korea War, 1950-1953					
T109	Question 1 - Yes: Southeast Asia/Viet Nam War 1950-1975					
T110	Question 1 - Yes: Grenada (Operation Urgent Fury, 1983					
T111	Question 1 - Yes: Panama (Operation Just Cause), 1989-1990					
T112	Question 1 - Yes: Desert Shield/Desert Storm, 1990-1991					
T113	Question 1 - Yes: Somalia Civil Ware, 1992-1993; 2009-					
T114	Question 1 - Yes: Operation Joint Guardian(Kosovo), 1999-					
T115	Question 1 - Yes: Operation Enduring Freedom (Afghanistan), 2001-					
T116	Question 1 - Yes: Operation Iraqi Freedom/Operation (Iraq), 2003-2011					
T117	Question 1 - Yes: Intervention in Syria, 2014-					
T118	Question 1 - Yes: Intervention in Iraq, 2014-					
T119	Question 1 - Yes: Other Deployment					
T120	Question 2 - No					
T121	Question 2 - Yes					
T122	Question 2 - Yes: Still treated for wound or injury? - No					
T123	Question 2 - Yes: Still treated for wound or injury? - Yes					
T124	Question 2 - Yes: Healthcare system name					
T125	Question 2 - Yes: Health Care Provider/Group name?					
T126	Question 2 - Yes: Location?					
T127	Question 3 - No					
T128	Question 3 - Yes					
T129	Question 3 - Yes: When was you last health related to the VA?					
T130	Question 3 - Yes: Were you ever or are you currently enrolled to a VA Medical Center?					
T131	Question 3 - Yes: Provider Name?					
T132	Question 3 - Yes: Name of VA Medical Center?					
T133	Question 3 - Yes: Location of VA Medical Center?					
T134	Question 4 - No:					
T135	Question 4 - Yes		4RNMilitaryScreeningSMMC1			
