import javax.imageio.plugins.jpeg.*;
import java.util.*;

// This class overrides the setCompressionQuality() method to workaround
// a problem in compressing JPEG images using the javax.imageio package.
public class MyImageWriteParam extends JPEGImageWriteParam {
	public MyImageWriteParam() {
		super(Locale.getDefault());
	}

//0 = low quality; 1 = high quality    
	public void setCompressionQuality(float quality) {
		if (quality < 0.0F || quality > 1.0F) {
			throw new IllegalArgumentException("Quality out-of-bounds!");
		}
		this.compressionQuality = quality;
	}
}
