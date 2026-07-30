using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.IO;
using System.Net;
using System.Configuration;
using System.Web;
using System.Data;
using System.Data.SqlClient;
using System.Data.SqlTypes;
using System.Xml;
using System.Diagnostics;
using System.Threading;
using System.Reflection;


namespace XferPulseCheckTriggersToHSF
{
    static class Constants
    {
        // define verbosity level constants used in OutputDebugInfo()
        public const int NO_OUTPUT = 0;
        public const int BASIC_INFO = 100;
        public const int DETAILED_INFO = 200;
        public const int MINUTIAE = 300;
    }

    class Program
    {
        static void Main(string[] args)
        {
            // Connect to SQL Server
            // Start transaction
            // Run pci_GetEDPCEventDetails stored proc
            // Submit PulseCheck trigger to HSF
            // If HSFStatus is successful
            //    Update interface_events.status to 'COMPLETE' using TpedMessageID as key
            //    Commit transaction
            // Else
            //    Update interface_events.status to 'FAILED' using TpedMessageID as key
            //    Rollback transaction
            // Close connection to SQL Server

            Program pgm = new Program();

            // In the Service Broker External Activator config file
            // (located at c:\Program Files\Service Broker\External Activator\Config\EAService.xml)
            // use the CmdLineArgs element to specify the arguments that this program needs:
            //      args[0]: serverName e.g., LH7U05CB3310QHD (if SQL Server instance name is the default, MSSQLSERVER) or LH7U05CB3310QHD\SQL2012 if using a non-default instance name, SQL2012 in this example
            //      args[1]: databaseName e.g., ibex
            //      args[2]: pathToLogFile e.g, "c:\\Service Broker\\XferPulseCheckTriggersToHSFLog.txt"
            //      args[3]: HSFURI (web address of HSF's FromEDPC service) e.g., "http://localhost:9980/trigger"
            //      args[4]: Time to sleep between retries
            //      args[5]: Amount to times to retry
            //      args[6]: VerboseThreshold e.g, NO_OUTPUT, BASIC_INFO, DETAILED_INFO, MINUTIAE; default value: MINUTIAE;
            //          int used to decide whether to output a debugging statement or not;
            //          if VerboseThreshold is not provided as a command line argument, it is defaulted to a value of MINUTIAE
            // as in Perl, backslashes need to be escaped with an additional backslash;
            // be sure to enclose the arguments in double quotes if they contain spaces
            // NOTE: as of 2/11/2015, no longer passing SQL Server instance name as an argument to this program; serverName includes the SQL Server instance name if necessary (see serverName note above)
            //
            // NOTE: as of 9/18/2015, in method OutputDebugInfo(), removed argument WaitForInput and the code that uses it;
            //  inadvertently setting this argument to "true" when the program is invoked by External Activator would cause the program to hang;
            //  also, added argument verbose; this value is compared to VerboseThreshold to decide whether to output the arg string or not;
            //
            //  <LaunchInfo>
            //      <ImagePath>C:\ServiceBroker\PulseCheckToHSF\XferPulseCheckTriggersToHSF.exe</ImagePath>
            //      <CmdLineArgs>LH7U05CB3310QHD ibex "c:\\Service Broker\\XferPulseCheckTriggersToHSFLog.txt" "http://localhost:9980/trigger" 20000 3 BASIC_INFO</CmdLineArgs>
            //      <WorkDir>c:\temp</WorkDir>
            //  </LaunchInfo>
            //
            //

            String serverName = args[0];
            String databaseName = args[1];
            String pathToLogFile = args[2];
            String HSFURI = args[3];
            int sleep = Int32.Parse(args[4]);
            int retry = Int32.Parse(args[5]);

            // can't just call OutputDebugInfo() here to document the
            // result of setting VerboseThreshold because output file
            // has not yet been set; so, note result in string settingArg4Result
            // and print the string after the output file has been opened
            String settingArg6Result = "";
            try
            {
                // if config file does not specify a verbose setting,
                // args[4] won't exist
                if (args.Length < 7)
                {
                    settingArg6Result = "arg6 doesn't exist (i.e. no value for it in <CmdLineArgs> of config file): setting to MINUTIAE";
                    pgm.setVerboseThreshold(Constants.MINUTIAE);
                }
                else
                {
                    switch (args[6])
                    {

                        case "NO_OUTPUT":
                            settingArg6Result = "arg6 case: setting to NO_OUTPUT";
                            pgm.setVerboseThreshold(Constants.NO_OUTPUT);
                            break;
                        case "BASIC_INFO":
                            settingArg6Result = "arg6 case: setting to BASIC_INFO";
                            pgm.setVerboseThreshold(Constants.BASIC_INFO);
                            break;
                        case "DETAILED_INFO":
                            settingArg6Result = "arg6 case: setting to DETAILED_INFO";
                            pgm.setVerboseThreshold(Constants.DETAILED_INFO);
                            break;
                        case "MINUTIAE":
                            settingArg6Result = "arg6 case: setting to MINUTIAE";
                            pgm.setVerboseThreshold(Constants.MINUTIAE);
                            break;
                        default:
                            settingArg6Result = "arg6 value in config file didn't match any of the info levels, hit the default case: setting to MINUTIAE";
                            pgm.setVerboseThreshold(Constants.MINUTIAE);
                            break;
                    }
                }
            }
            catch (Exception e)
            {
                // Caught exception setting VerboseThreshold (most likely due to null value); setting VerboseThreshold to Constants.MINUTIAE;
                settingArg6Result = "arg6 caught exception - setting to MINUTIAE; exception is " + e.Message;
                pgm.setVerboseThreshold(Constants.MINUTIAE);
            }

            //FileStream fs = new FileStream(@"c:\\temp\\XferPulseCheckTriggersToHSFLog.txt", FileMode.Append);
            FileStream fs = new FileStream(pathToLogFile, FileMode.Append);
            StreamWriter writer = new StreamWriter(fs);
            writer.AutoFlush = true;
            // Redirect standard output from the console to the output file.
            Console.SetOut(writer);

            pgm.OutputDebugInfo("", Constants.BASIC_INFO);
            pgm.OutputDebugInfo("PulseCheckToHSF: Main: On entry", Constants.BASIC_INFO);
            pgm.OutputDebugInfo("PulseCheckToHSF Main: " + settingArg6Result, Constants.MINUTIAE);
            String arg6Value = (args.Length < 7) ? "" : args[6];
            pgm.OutputDebugInfo("PulseCheckToHSF Main: arguments: '" + serverName + "', '" + databaseName + "', '" + pathToLogFile + "', '" + HSFURI + "', '" + sleep + "', '" + retry + "', '" + arg6Value + "'", Constants.DETAILED_INFO);
            pgm.OutputDebugInfo("PulseCheckToHSF: Main: opening connection to database...", Constants.DETAILED_INFO);

            SqlConnection conn = pgm.ConnectToDb(serverName, databaseName);
            if (conn.State != ConnectionState.Open)
            {
                pgm.OutputDebugInfo("PulseCheckToHSF: Main: Error opening connection to database server; aborting.\r\n\r\n", Constants.BASIC_INFO);
                System.Environment.Exit(667);
            }

            pgm.OutputDebugInfo("PulseCheckToHSF: Main: Opened database successfully");

            // Start a transaction before issuing the RECEIVE that pulls a message off the Target queue;
            // if an error occurs anywhere in our process of transferring the PulseCheck event
            // to HSF, we'll need to rollback the RECEIVE so the message goes back 
            // on the queue to be reprocessed

            Boolean messagesToProcess;

            do
            {
                // note that we're creating a separate transaction for each RECEIVE from the Target Queue;
                // this could be suboptimal from a performance standpoint;

                // if we received all the messages in the queue on a single transaction, it might give better performance;
                // however, it would greatly complicate the processing:
                // say, for example, messages one & two of five process successfully and are sent to HSF; the
                // third message fails; if we were to roll back the transaction now, messages one & two (which
                // have already been sent to HSF) would be placed back on the queue as well as messages three,
                // four and five; this is obviously not what we want; so, the slight performance hit seems
                // preferable to greater processing complexity

                SqlTransaction trans = conn.BeginTransaction();
                pgm.OutputDebugInfo("PulseCheckToHSF: Just before RunGetEDPCEventDetails...", Constants.DETAILED_INFO);
                pgm.RunGetEDPCEventDetails(conn, ref trans, out messagesToProcess);

                if (messagesToProcess)
                {
                    // ProcessMessage() will commit the transaction if all goes well

                    int retryCount = 1;
                    bool status = false;
                    bool handleException = false;
                    
                    pgm.OutputDebugInfo("DEBUG: Entering while loop for retries", Constants.MINUTIAE);

                    while (retryCount <= retry && status == false)
                    {

                        pgm.OutputDebugInfo("DEBUG: Retry Count: " + retryCount, Constants.MINUTIAE);

                        if (retryCount > 1)
                        {
                            // Give system time before retry
                            pgm.OutputDebugInfo("DEBUG: Sleeping FOR: " + sleep / 1000 + " secs", Constants.MINUTIAE);
                            System.Threading.Thread.Sleep(sleep);
                        }


                        if (retryCount == retry)
                        {
                            // After final retry handle exception => shutdown target queue
                            handleException = true;
                        }

                        status = pgm.ProcessMessage(conn, trans, writer, HSFURI, handleException);

                        retryCount++;
                    }

                }
                else
                {
                    // no message read from Target Queue but a transaction is open; commit it.
                    // note that it probably doesn't matter whether we commit or roll back;
                    // if no message were received from the Target Queue, no message would be
                    // pushed back onto the queue if we rolled back the transaction
                    pgm.OutputDebugInfo("PulseCheckToHSF: Main: No messages to process; committing the open transaction.", Constants.BASIC_INFO);
                    trans.Commit();
                }
            } while (messagesToProcess);

            pgm.OutputDebugInfo("PulseCheckToHSF: Main: Just before connection close...", Constants.DETAILED_INFO);
            conn.Close();

            pgm.OutputDebugInfo("PulseCheckToHSF: Main: pgm.TpedMessageID = '" + pgm.getTpedMessageID() + "', pgm.ConversationHandle = '" + pgm.getConversationHandle() + "', pgm.WebserviceResponseXML = '" + pgm.WebserviceResponseXML + "', pgm.CompleteTriggerXML = '" + pgm.getCompleteTriggerXML() + "', pgm.WebserviceResponseStatusCode = '" + pgm.getWebserviceResponseStatusCode() + "'", Constants.DETAILED_INFO);
            pgm.OutputDebugInfo("PulseCheckToHSF: Main: Program complete.", Constants.BASIC_INFO);
            writer.Close();

        } // end Main()

        private string CompleteTriggerXML;
        private string getCompleteTriggerXML() { return (CompleteTriggerXML); }
        private void setCompleteTriggerXML(string ctx) { CompleteTriggerXML = ctx; }

        private SqlGuid ConversationHandle;
        private SqlGuid getConversationHandle() { return (ConversationHandle); }
        private void setConversationHandle(SqlGuid ch) { ConversationHandle = ch; }

        private string MessageTypeName;
        private string getMessageTypeName() { return (MessageTypeName); }
        private void setMessageTypeName(string mtn) { MessageTypeName = mtn; }

        private SqlInt32 TpedMessageID;
        private SqlInt32 getTpedMessageID() { return (TpedMessageID); }
        private void setTpedMessageID(Int32 msgID) { TpedMessageID = msgID; }

        private int VerboseThreshold;
        private int getVerboseThreshold() { return (VerboseThreshold); }
        private void setVerboseThreshold(int vt) { VerboseThreshold = vt; }

        private SqlInt32 WebserviceResponseStatusCode;
        private SqlInt32 getWebserviceResponseStatusCode() { return (WebserviceResponseStatusCode); }
        private void setWebserviceResponseStatusCode(Int32 wrsc) { WebserviceResponseStatusCode = wrsc; }

        protected string WebserviceResponseXML;
        protected string getWebserviceResponseXML() { return (WebserviceResponseXML); }
        protected void setWebserviceResponseXML(string wrx) { WebserviceResponseXML = wrx; }

        private SqlConnection ConnectToDb(string Server, string Db)
        {

            SqlConnection conn = new SqlConnection();
            try
            {
                conn.ConnectionString =
                    "Data Source=" + Server + ";" +
                    "Initial Catalog=" + Db + ";" +
                    "Integrated Security=SSPI;";
                conn.Open();
            }
            catch (Exception e)
            {
                OutputDebugInfo("Failed to open connection to SQL Server " + Server + ", database " + Db + ": " + e.Message, Constants.BASIC_INFO);
            }
            return (conn);
        }

        private void HandleCommunicationException(SqlConnection conn, SqlTransaction trans, StreamWriter writer, Exception e, int exitErrorNum)
        {
            string errorType;

            errorType = "Exception";
            if (e is WebException)
            {
                errorType = "WebException";
            }


            this.OutputDebugInfo("PulseCheckToHSF: HandleCommunicationException Webexception - Sent to HSF: '" + this.getCompleteTriggerXML() + "', Returned from HSF: '" + this.getWebserviceResponseXML() + "'", Constants.BASIC_INFO);

            this.OutputDebugInfo("PulseCheckToHSF: HandleCommunicationException: Communication failure - Roll back transaction so this message can be reprocessed when HSF is back up.", Constants.BASIC_INFO);
            trans.Rollback();               // rollback so that this message can be reprocessed

            // create a new transaction so we can disable EDPCEventTargetQueue
            this.OutputDebugInfo("PulseCheckToHSF: HandleCommunicationException: Creating new transaction to use in disabling EDPCEventTargetQueue", Constants.DETAILED_INFO);
            this.OutputDebugInfo("PulseCheckToHSF: HandleCommunicationException: Connect failure - Disable EDPCEventTargetQueue to suspend processing until HSF is back up.", Constants.BASIC_INFO);
            trans = conn.BeginTransaction();

            this.OutputDebugInfo("DEBUG: Turning Off Target Queue RunSetEDPCEventTargetQueueStatus", Constants.MINUTIAE);
            trans = this.RunSetEDPCEventTargetQueueStatus(conn, trans, "OFF");                     // disable EDPCEventTargetQueue
            trans = this.RunEnterErrorMessageInPIEInfoLog(conn, trans, this.getTpedMessageID());    // note failure in TPED log
            trans.Commit();


            this.OutputDebugInfo("PulseCheckToHSF: HandleCommunicationException: " + errorType + " - Close connection to database.", Constants.BASIC_INFO);
            conn.Close();                   // close database connection
            this.OutputDebugInfo("PulseCheckToHSF: HandleCommunicationException: " + errorType + " - Close log file.", Constants.BASIC_INFO);
            writer.Close();                 // close log file                   
            this.OutputDebugInfo("PulseCheckToHSF: HandleCommunicationException: " + errorType + " - Exit with status code " + exitErrorNum.ToString() + " to indicate inability to connect to HSF, disabling Target queue.", Constants.BASIC_INFO);
            System.Environment.Exit(exitErrorNum);   // exit indicating queue disabled due to inability to connect to HSF, disabling Target queue

        }

        // NOTE: can call OutputDebugInfo with just the info argument;
        // providing a default value for an argument makes it optional;
        public void OutputDebugInfo(string info, int verbose = Constants.MINUTIAE)
        {
            if ((getVerboseThreshold() == Constants.NO_OUTPUT) || (verbose < 1) || (verbose > getVerboseThreshold()))
            {
                return;
            }
            System.Console.WriteLine(DateTime.Now.ToString("yyyyMMdd HH:mm:ss.ffff") + " - " + info);
            if (EventLog.SourceExists("PulseCheckToHSF"))
            {
                System.Console.WriteLine("PulseCheckToHSF", info);
            }
            System.Console.Out.Flush();
        }

        private void ParseWebserviceResponse(string responseString)
        {
            setWebserviceResponseXML(responseString);

            // parse the xml for the StatusCode returned from the webservice
            XmlDocument doc = new XmlDocument();
            doc.LoadXml(getWebserviceResponseXML());

            // Create an attribute.
            XmlAttribute attr = doc.CreateAttribute("TpedMessageID");
            attr.Value = getTpedMessageID().ToString();

            // Add the new node to the document. 
            doc.DocumentElement.SetAttributeNode(attr);

            // Save the modified response xml
            setWebserviceResponseXML(doc.InnerXml);

            XmlNodeList elemList = doc.GetElementsByTagName("StatusCode");
            setWebserviceResponseStatusCode(Convert.ToInt32(elemList[0].InnerXml));

            OutputDebugInfo("ParseWebserviceResponse: modified webresponse = '" + getWebserviceResponseXML() + "', webservice response status code = '" + getWebserviceResponseStatusCode() + "'", Constants.MINUTIAE);
        }

        private bool ProcessMessage(SqlConnection conn, SqlTransaction trans, StreamWriter writer, String HSFURI, bool handleException)
        {

            try
            {
                // ck message; if it is an error message, do not send attempt to send it;
                // rather, close conversation with error and commit transaction
                // so the message will not be rolled back on the queue (where trying
                // repeatedly to process it will result in the dreaded 'poison message'
                // scenario
                OutputDebugInfo("PulseCheckToHSF: ProcessMessage(): getMessageTypeName() returns " + getMessageTypeName(), Constants.BASIC_INFO);
                if (getMessageTypeName().Equals("EDPCEventCloseConversationMessage", StringComparison.Ordinal))
                {
                    OutputDebugInfo("PulseCheckToHSF: Received close conversation message; ending conversation normally.", Constants.BASIC_INFO);
                    SqlCommand cmd = new SqlCommand("dbo.pci_EndEDPCEventConversationNormally", conn, trans);

                    cmd.CommandType = CommandType.StoredProcedure;
                    cmd.Transaction = trans;

                    cmd.Parameters.Add("@ConversationHandle", SqlDbType.UniqueIdentifier).Value = getConversationHandle();
                    cmd.Parameters.Add("@RETURN_VALUE", SqlDbType.Int);
                    cmd.Parameters["@RETURN_VALUE"].Direction = ParameterDirection.ReturnValue;

                    cmd.ExecuteNonQuery();

                    int rtn = (int)cmd.Parameters["@RETURN_VALUE"].Value;

                    if (rtn == 0)
                    {
                        OutputDebugInfo("PulseCheckToHSF: Conversation " + getConversationHandle() + " closed normally.", Constants.BASIC_INFO);
                    }
                    else
                    {
                        OutputDebugInfo("PulseCheckToHSF: ERROR! Failed to close conversation " + getConversationHandle() + " normally. Must close manually.", Constants.BASIC_INFO);
                    }
                }
                else if (ReceivedMessageIsTrigger(getCompleteTriggerXML()))
                {
                    // trigger message - send it
                    OutputDebugInfo("PulseCheckToHSF: Just before SendToHSF...");
                    SendToHsf(getCompleteTriggerXML(), HSFURI);
                    OutputDebugInfo("PulseCheckToHSF: Just before RunCompleteEDPCEventTransfer...");
                    trans = RunCompleteEDPCEventTransfer(conn, trans);
                    OutputDebugInfo("PulseCheckToHSF: Just after RunCompleteEDPCEventTransfer.");
                }
                else
                {
                    // non-trigger message; close conversation with error
                    OutputDebugInfo("Not a PulseCheck trigger message; ending conversation with error.", Constants.BASIC_INFO);
                    SqlCommand cmd = new SqlCommand("dbo.pci_EndEDPCEventConversationWithError", conn, trans);

                    cmd.CommandType = CommandType.StoredProcedure;
                    cmd.Transaction = trans;

                    cmd.Parameters.Add("@ConversationHandle", SqlDbType.UniqueIdentifier).Value = getConversationHandle();
                    cmd.Parameters.Add("@ErrorCode", SqlDbType.Int).Value = 666;
                    cmd.Parameters.Add("@ErrorDesc", SqlDbType.NVarChar).Value = "Not a PulseCheck trigger message.";
                    cmd.Parameters.Add("@RETURN_VALUE", SqlDbType.Int);
                    cmd.Parameters["@RETURN_VALUE"].Direction = ParameterDirection.ReturnValue;

                    cmd.ExecuteNonQuery();

                    int rtn = (int)cmd.Parameters["@RETURN_VALUE"].Value;

                    if (rtn == 0)
                    {
                        OutputDebugInfo("Conversation " + getConversationHandle() + " closed with error.", Constants.BASIC_INFO);
                    }
                    else
                    {
                        OutputDebugInfo("ERROR! Failed to close conversation " + getConversationHandle() + " with error.", Constants.BASIC_INFO);
                    }
               }

            }
            catch (WebException e)
            {
                OutputDebugInfo("ERROR! WebException");

                if (handleException)
                {
                    HandleCommunicationException(conn, trans, writer, e, 668);
                }

                return false;
            }
            catch (Exception e)
            {
                OutputDebugInfo("ERROR! Exception");

                if (handleException)
                {
                    HandleCommunicationException(conn, trans, writer, e, 666);
                }

                return false;
            }

            // Everything appears to have gone as expected; complete the message RECEIVE
            OutputDebugInfo("PulseCheckToHSF: ProcessMessage(): Just before commit...\r\n", Constants.BASIC_INFO);
            trans.Commit();

            return true;
        }

        private Boolean ReceivedMessageIsTrigger(string messageXml)
        {
            OutputDebugInfo("ReceivedMessageIsTrigger: on entry, messageXml = '" + messageXml + "'", Constants.MINUTIAE);
            using (XmlReader xrdr = XmlReader.Create(new StringReader(messageXml)))
            {
                // see if message contains the Trigger element
                if (xrdr.ReadToFollowing("Trigger"))
                {
                    return true;
                }
                return false;
            }
        }

        private SqlTransaction RunCompleteEDPCEventTransfer(SqlConnection conn, SqlTransaction trans)
        {
            SqlCommand cmd = new SqlCommand("dbo.pci_CompleteEDPCEventTransfer", conn, trans);

            // NOTE: CommandType requires "using System.Data;"
            cmd.CommandType = CommandType.StoredProcedure;
            cmd.Transaction = trans;

            cmd.Parameters.Add("@ConversationHandle", SqlDbType.UniqueIdentifier).Value = getConversationHandle();
            cmd.Parameters.Add("@WebserviceResponseStatusCode", SqlDbType.Int).Value = getWebserviceResponseStatusCode();
            cmd.Parameters.Add("@WebserviceResponseXML", SqlDbType.Xml).Value = getWebserviceResponseXML();
            cmd.Parameters.Add("@RETURN_VALUE", SqlDbType.Int);
            cmd.Parameters["@RETURN_VALUE"].Direction = ParameterDirection.ReturnValue;

            // NOTE: since we're not returning results or our own output parameters,
            // (SQL Server silently adds the integer output parameter @RETURN_VALUE
            // to every stored procedure execution, however, you must declare it as above)
            // we can use cmd.ExecuteNonQuery() instead of cmd.ExecuteReader() 
            cmd.ExecuteNonQuery();

            int rtn = (int)cmd.Parameters["@RETURN_VALUE"].Value;

            OutputDebugInfo("PulseCheckToHSF: CompleteEDPCEventTransfer: return value = '" + rtn.ToString() + "'", Constants.DETAILED_INFO);

            return (trans);
        }


        private SqlTransaction RunEnterErrorMessageInPIEInfoLog(SqlConnection conn, SqlTransaction trans, SqlInt32 TpedMessageID)
        {
            SqlCommand cmd = new SqlCommand("dbo.pci_EnterErrorMessageInPIEInfoLog", conn, trans);

            OutputDebugInfo("EnterErrorMessageInPIEInfoLog: entering error message for TpedMessageID = " + TpedMessageID + "'", Constants.DETAILED_INFO);

            // NOTE: CommandType requires "using System.Data;"
            cmd.CommandType = CommandType.StoredProcedure;
            cmd.Transaction = trans;

            cmd.Parameters.Add("@TpedMessageId", SqlDbType.Int).Value = TpedMessageID;
            cmd.Parameters.Add("@RETURN_VALUE", SqlDbType.Int);
            cmd.Parameters["@RETURN_VALUE"].Direction = ParameterDirection.ReturnValue;

            cmd.ExecuteNonQuery();

            int rtn = (int)cmd.Parameters["@RETURN_VALUE"].Value;

            OutputDebugInfo("EnterErrorMessageInPIEInfoLog: return value = '" + rtn.ToString() + "'", Constants.DETAILED_INFO);

            return (trans);
        }


        private SqlTransaction RunSetEDPCEventTargetQueueStatus(SqlConnection conn, SqlTransaction trans, string queueStatus)
        {
            OutputDebugInfo("RunSetEDPCEventTargetQueueStatus: on entry; SetQueueStatusTo = " + queueStatus, Constants.DETAILED_INFO);
            SqlCommand cmd = new SqlCommand("dbo.pci_SetEDPCEventTargetQueueStatus", conn, trans);

            cmd.CommandType = CommandType.StoredProcedure;
            cmd.Transaction = trans;

            cmd.Parameters.Add("@SetQueueStatusTo", SqlDbType.NVarChar).Value = queueStatus;
            cmd.Parameters.Add("@RETURN_VALUE", SqlDbType.Int);
            cmd.Parameters["@RETURN_VALUE"].Direction = ParameterDirection.ReturnValue;

            OutputDebugInfo("RunSetEDPCEventTargetQueueStatus: just before executing the query", Constants.DETAILED_INFO);
            cmd.ExecuteNonQuery();
            OutputDebugInfo("RunSetEDPCEventTargetQueueStatus: just after executing the query", Constants.DETAILED_INFO);

            int rtn = (int)cmd.Parameters["@RETURN_VALUE"].Value;
            OutputDebugInfo("RunSetEDPCEventTargetQueueStatus: on exit, return value = " + rtn, Constants.DETAILED_INFO);
            return (trans);
        }

        private void RunGetEDPCEventDetails(SqlConnection conn, ref SqlTransaction trans, out Boolean messagesFound)
        {
            OutputDebugInfo("PulseCheckToHSF: GetEDPCEventDetails: on entry", Constants.BASIC_INFO);

            SqlCommand cmd = new SqlCommand("dbo.pci_GetEDPCEventDetails", conn);

            // NOTE: CommandType requires "using System.Data;"
            cmd.CommandType = CommandType.StoredProcedure;
            cmd.Transaction = trans;

            OutputDebugInfo("PulseCheckToHSF: GetEDPCEventDetails: just before creating sqlparameters", Constants.MINUTIAE);

            // NOTE: Must set the "direction" of the variable, that is, indicate that
            // this is an output parameter; by default it is an input parameter
            cmd.Parameters.Add("@CompleteTriggerXMLOut", SqlDbType.Xml);
            cmd.Parameters["@CompleteTriggerXMLOut"].Direction = ParameterDirection.Output;

            cmd.Parameters.Add("@ConversationHandle", SqlDbType.UniqueIdentifier);
            cmd.Parameters["@ConversationHandle"].Direction = ParameterDirection.Output;

            SqlParameter outputParam = new SqlParameter();
            outputParam.ParameterName = "@MessageTypeName";
            outputParam.SqlDbType = System.Data.SqlDbType.VarChar;
            outputParam.Direction = System.Data.ParameterDirection.Output;
            outputParam.Size = 128;
            cmd.Parameters.Add(outputParam);

            cmd.Parameters.Add("@RETURN_VALUE", SqlDbType.Int);
            cmd.Parameters["@RETURN_VALUE"].Direction = ParameterDirection.ReturnValue;

            //cmd.Parameters.Add("@MessageTypeName", SqlDbType.NVarChar);
            //cmd.Parameters.SqlDbType = SqlDbType.NVarChar;
            //cmd.Parameters["@MessageTypeName"].Direction = ParameterDirection.Output;

            OutputDebugInfo("PulseCheckToHSF: GetEDPCEventDetails: just before ExecuteReader()", Constants.MINUTIAE);

            //using (SqlDataReader reader = cmd.ExecuteReader())
            // NOTE: must close the reader before attempting to read the output parameters
            //reader.Close();
            try
            {
                cmd.ExecuteNonQuery();

                int rtn = (int)cmd.Parameters["@RETURN_VALUE"].Value;
                if (rtn == 1)
                {
                    messagesFound = false;
                    return;
                }
                else
                {
                    messagesFound = true;
                }

                if (cmd != null && cmd.Parameters["@CompleteTriggerXMLOut"].Value != DBNull.Value)
                {
                    setCompleteTriggerXML(cmd.Parameters["@CompleteTriggerXMLOut"].Value.ToString());
                    OutputDebugInfo("PulseCheckToHSF: GetEDPCEventDetails: CompleteTriggerXMLOut = '" + getCompleteTriggerXML() + "'", Constants.MINUTIAE);
                }
                else
                {
                    OutputDebugInfo("PulseCheckToHSF: GetEDPCEventDetails: CompleteTriggerXMLOut is NULL!", Constants.MINUTIAE);
                }

                // NOTE: this is an example of reading xml from a program variable instead of a file;
                // hard to find a clear example of this on the web
                using (XmlReader xrdr = XmlReader.Create(new StringReader(getCompleteTriggerXML())))
                {
                    // NOTE: TPED message ID appears in the trigger XML as "ID" attribute on "Trigger" element
                    if (xrdr.ReadToFollowing("Trigger"))
                    {
                        xrdr.MoveToAttribute("ID");
                        setTpedMessageID(Convert.ToInt32(xrdr.Value));
                    }
                }


                if (cmd != null && cmd.Parameters["@ConversationHandle"].Value != DBNull.Value && cmd.Parameters["@MessageTypeName"].Value != DBNull.Value)
                {
                    setConversationHandle(new Guid(cmd.Parameters["@ConversationHandle"].Value.ToString()));
                    setMessageTypeName(cmd.Parameters["@MessageTypeName"].Value.ToString());
                }

                OutputDebugInfo("GetEDPCEventDetails: at completion CompleteTriggerXML = '" + getCompleteTriggerXML() + "', ConversationHandle = '" + getConversationHandle() + "', TriggerID = '" + getTpedMessageID() + "', MessageTypeName = '" + getMessageTypeName() + "'", Constants.MINUTIAE);
            }
            catch (Exception e)
            {
                OutputDebugInfo("PulseCheckToHSF: RunGetEDPCEventDetails: Caught exception running cmd.ExecuteNonQuery()! " + e.Message, Constants.BASIC_INFO);
                OutputDebugInfo("PulseCheckToHSF: RunGetEDPCEventDetails: Due to exception, setting messagesFound = false", Constants.BASIC_INFO);
                messagesFound = false;
            }

            //return (trans);
        }

        private void SendToHsf(string pulseCheckTrigger, String targetUri)
        {

            OutputDebugInfo("PulseCheckToHSF: SendToHsf: On entry. pulseCheckTrigger = '" + pulseCheckTrigger + "'..", Constants.MINUTIAE);
            Uri address = new Uri(targetUri);
            //Uri address = new Uri("http://localhost:9980/trigger");
            //Uri address = new Uri("http://ross-intdev:9980/trigger");

            // Create the web request
            OutputDebugInfo("PulseCheckToHSF: SendToHsf: Just before System.Net.ServicePointManager.Expect100Continue = false...", Constants.MINUTIAE);
            System.Net.ServicePointManager.Expect100Continue = false;
            OutputDebugInfo("PulseCheckToHSF: SendToHsf: Just after System.Net.ServicePointManager.Expect100Continue = false...", Constants.MINUTIAE);
            OutputDebugInfo("PulseCheckToHSF: SendToHsf: Creating web request...", Constants.MINUTIAE);
            HttpWebRequest request = WebRequest.Create(address) as HttpWebRequest;
            OutputDebugInfo("PulseCheckToHSF: SendToHsf: Setting Method to POST, ContentType to 'text/xml', Timeout to 10000, KeepAlive to false, Expect100Continue to false...", Constants.MINUTIAE);

            // Set type to POST  
            OutputDebugInfo("PulseCheckToHSF: SendToHsf: Setting Method to POST...", Constants.MINUTIAE);
            request.Method = "POST";
            OutputDebugInfo("PulseCheckToHSF: SendToHsf: Setting ContentType to 'text/xml'...", Constants.MINUTIAE);
            request.ContentType = "text/xml"; // was application/xml - will this be the solution?
            OutputDebugInfo("PulseCheckToHSF: SendToHsf: Setting Timeout to 10000...", Constants.MINUTIAE);
            request.Timeout = 10000; // abort the REST call if no response after 10 seconds
            OutputDebugInfo("PulseCheckToHSF: SendToHsf: Setting KeepAlive to false...", Constants.MINUTIAE);
            request.KeepAlive = false;  // do this to try to fix protocol errors returned by HSF
            //OutputDebugInfo("PulseCheckToHSF: SendToHsf: Setting Expect100Continue to false...");
            //request.ServicePoint.Expect100Continue = false; // another attempt at fixing the 'The server committed a protocol violation. Section=ResponseStatusLine' error
            //request.ProtocolVersion = System.Net.HttpVersion.Version10; // do this to try to fix protocol errors returned by HSF

            // NOTE: 1/30/2015 - it appears that setting Expect100Continue to false has fixed the 'The server committed a protocol violation. Section=ResponseStatusLine' error;
            // HTTP1.1 servers are supposed to respond to a POST message with 100Continue; HSF's server seems not to. The C#/.NET libraries interpret this as a protocol violation.

            // Create a byte array of the data we want to send  
            // NOTE: don't need to call HttpUtility.UrlEncode() on the trigger xml; we'll get a '400 Bad Request' if we do
            //byte[] byteData = UTF8Encoding.UTF8.GetBytes(pulseCheckTrigger.ToString());
            OutputDebugInfo("PulseCheckToHSF: SendToHsf: Just before creating byteData via ASCIIEncoding()...", Constants.MINUTIAE);
            byte[] byteData = new ASCIIEncoding().GetBytes(pulseCheckTrigger.ToString());
            OutputDebugInfo("PulseCheckToHSF: SendToHsf: Just after creating byteData via ASCIIEncoding()...", Constants.MINUTIAE);

            // Set the content length in the request headers  
            request.ContentLength = byteData.Length;

            // Set Proxy to null to avoid 12 second delay in sending
            request.Proxy = null;

            try
            {

                // Write data  
                using (Stream postStream = request.GetRequestStream())
                {
                    OutputDebugInfo("PulseCheckToHSF: GetRequestStream: sending...", Constants.DETAILED_INFO);
                    postStream.Write(byteData, 0, byteData.Length);
                }

                // Get response  
                using (HttpWebResponse response = request.GetResponse() as HttpWebResponse)
                {
                    // Get the response stream  
                    using (StreamReader reader = new StreamReader(response.GetResponseStream()))
                    {
                        OutputDebugInfo("PulseCheckToHSF: GetResponseStream: just before setWebserviceResponseXML", Constants.MINUTIAE);
                        setWebserviceResponseXML((reader.ReadToEnd()));
                        OutputDebugInfo("PulseCheckToHSF: GetResponseStream: just after setWebserviceResponseXML", Constants.MINUTIAE);
                    }
                }

                // parse the xml for the StatusCode returned from the webservice
                ParseWebserviceResponse(getWebserviceResponseXML());

                OutputDebugInfo("PulseCheckToHSF: Getting HSF response: modified webresponse = '" + getWebserviceResponseXML() + "'", Constants.BASIC_INFO);
                OutputDebugInfo("PulseCheckToHSF: Webservice response code = '" + getWebserviceResponseStatusCode() + "'", Constants.MINUTIAE);
            }
            catch (WebException e)
            {
                OutputDebugInfo("Getting HSF response: Webexception raised! " + e.Message, Constants.BASIC_INFO);
                OutputDebugInfo("Webexception - Sent to HSF: '" + System.Text.Encoding.Default.GetString(byteData) + "', Returned from HSF: '" + getWebserviceResponseXML() + "'", Constants.BASIC_INFO);

                switch (e.Status)
                {
                    case WebExceptionStatus.ConnectFailure:
                        OutputDebugInfo("PulseCheckToHSF: GetRequestStream: Connect failure - Strother Martin error ('What we have here is failure to communicate')! Is HSF FromEDPC service running?", Constants.BASIC_INFO);
                        throw;
                    //break;
                    case WebExceptionStatus.Timeout:
                        OutputDebugInfo("PulseCheckToHSF: GetRequestStream: Timeout occurred.", Constants.BASIC_INFO);
                        throw;
                    //break;
                    case WebExceptionStatus.ServerProtocolViolation:
                        OutputDebugInfo("PulseCheckToHSF: GetRequestStream: ServerProtocolViolation: see what actually was returned from webservice...", Constants.BASIC_INFO);

                        if (e.Response != null)
                        {
                            OutputDebugInfo("PulseCheckToHSF: SendToHSF: in ServerProtocolViolation handling; response is non-null; parse it", Constants.BASIC_INFO);
                            using (var errorResponse = (HttpWebResponse)e.Response)
                            {
                                using (var reader = new StreamReader(errorResponse.GetResponseStream()))
                                {
                                    string error = reader.ReadToEnd();
                                    ParseWebserviceResponse(error);
                                }
                            }
                        }
                        else
                        {
                            OutputDebugInfo("PulseCheckToHSF: error response is null; nothing to parse.", Constants.BASIC_INFO);
                        }


                        throw;
                    default:
                        OutputDebugInfo("PulseCheckToHSF: GetRequestStream: something other than Connect Failure, Timeout or ServerProtocolViolation occurred.", Constants.BASIC_INFO);
                        throw;
                    //break;
                }
            }
            catch (Exception e)
            {
                OutputDebugInfo("Getting HSF response: Exception raised! " + e.Message, Constants.BASIC_INFO);
                string sentThis = System.Text.Encoding.Default.GetString(byteData);
                OutputDebugInfo("Sent to HSF: '" + sentThis + "', Returned from HSF: '" + getWebserviceResponseXML(), Constants.BASIC_INFO);
                throw;
            }
        }
    }
}

