package dialogs;

import javax.swing.JOptionPane;

import presentation.DefaultView;

public class ErrorDialog {
	protected static String title = "PulseCheck Scanning Error";
	
	public static final int OK = 0;
	public static final int DELETE = 1;
	
	public static void showMessage(String message, String title, DefaultView parent) {
		JOptionPane.showMessageDialog(parent, message, title, JOptionPane.ERROR_MESSAGE);
	}
	
	public static int showConfirmation(String message, String title, Object[] buttons, DefaultView parent) {
		int buttonTypes = (buttons.length == 2) ? JOptionPane.YES_NO_OPTION : JOptionPane.YES_NO_CANCEL_OPTION;
		int selectedValue = JOptionPane.showOptionDialog(
			parent, message, title, buttonTypes, JOptionPane.ERROR_MESSAGE, null, buttons, buttons[0]
		);
		return selectedValue;
	}
}
