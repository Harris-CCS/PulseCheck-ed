package eventListeners;

import java.awt.event.ItemEvent;
import java.awt.event.ItemListener;

import javax.swing.JComboBox;

import scanning.Scanner;
import exceptions.PulsecheckException;

public class updateModeListener implements ItemListener{
	private Scanner scannerDriver;
	private JComboBox modesDropdown;
	
	public updateModeListener(Scanner scannerDriver, JComboBox target) {
		super();
		this.scannerDriver = scannerDriver;
		this.modesDropdown = target;
	}
	
	@Override
	public void itemStateChanged(ItemEvent event) {
		if (event.getStateChange() == ItemEvent.SELECTED) {
			try {
				String[] modes = scannerDriver.getModes();
				modesDropdown.removeAllItems();
				for (String mode : modes) {
					modesDropdown.addItem(mode);
				}
			} catch (PulsecheckException e1) {
				// Error logged in scannerDriver
				// ALERT.SHOW_ERROR(msg);
			}
		}
	}
}
