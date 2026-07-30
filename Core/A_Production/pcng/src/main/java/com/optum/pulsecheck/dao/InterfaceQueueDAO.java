package com.optum.pulsecheck.dao;

import java.io.File;

import javax.xml.bind.JAXBContext;
import javax.xml.bind.JAXBException;
import javax.xml.bind.Marshaller;

import com.optum.pulsecheck.model.Site;

public class InterfaceQueueDAO extends BaseDAO {
	public static void writeInterfaceQueueFile(Object obj, String queue, String fileName, Site site) {
		try {
			File file = new File(site.getRoot() + "link" + File.separator + queue + File.separator + fileName);
			JAXBContext jaxbContext = JAXBContext.newInstance(obj.getClass());
			Marshaller jaxbMarshaller = jaxbContext.createMarshaller();
			jaxbMarshaller.setProperty(Marshaller.JAXB_FORMATTED_OUTPUT, true);
			jaxbMarshaller.marshal(obj, file);
		} catch (JAXBException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
	}
}
