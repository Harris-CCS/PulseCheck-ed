package dialogs;

import presentation.DefaultView;

public class UploadingDialog extends ErrorDialog {
	public static int uploadError(DefaultView parent, int page) {
		String message = "An error occured while uploading page " + page + "."
			+ "\nClick OK to keep the pages already scanned or "
			+ "click DELETE to delete the pages already scanned.";
		Object[] buttons = {"OK", "DELETE"};
		return showConfirmation(message, title, buttons, parent);
	}
	
	public static int uploadErrorBackEnd(DefaultView parent, String message) {
		Object[] buttons = { "OK", "DELETE" };
		return showConfirmation(message, title, buttons, parent);
	}
	
	public static void pagesDeleted(DefaultView parent) {
		showMessage("The pages scanned so far have been deleted.", title, parent);
	}
	
}
