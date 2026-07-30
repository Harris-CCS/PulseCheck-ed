package imageprocessing;

import java.awt.Color;
import java.awt.Graphics;
import java.awt.image.BufferedImage;

import com.digitalpersona.uareu.*;
import com.digitalpersona.uareu.Fid.Fiv;

public class ImageRenderer {
  private static final long serialVersionUID = 5;
  private BufferedImage _image;

  public BufferedImage getImageFromFid(Fid image){
    Fiv view = image.getViews()[0];
    _image = new BufferedImage(view.getWidth(), view.getHeight(), BufferedImage.TYPE_BYTE_GRAY);
    _image.getRaster().setDataElements(0, 0, view.getWidth(), view.getHeight(), view.getImageData());

    int width = view.getWidth() / 4;
    int height = view.getHeight() / 4;
    BufferedImage resized = new BufferedImage(width, height, BufferedImage.TYPE_BYTE_GRAY);

    Graphics g = resized.createGraphics();
    g.drawImage(_image, 0, 0, width, height, null);
    g.dispose();
    _image = resized;

    return _image;
  }

  public BufferedImage redMonochrome(BufferedImage grayImage) {
      int width = grayImage.getWidth();
      int height = grayImage.getHeight();

      BufferedImage colorImage = new BufferedImage(width, height, BufferedImage.TYPE_INT_RGB);

      for (int y = 0; y < height; y++) {
          for (int x = 0; x < width; x++) {
              Color grayColor = new Color(grayImage.getRGB(x, y));
              int gray = grayColor.getRed();

              int threshold = 200;
              int defaultValue = 255;
              int red = defaultValue;
              int green = defaultValue;
              int blue = defaultValue;
              
              if (gray < threshold) {
                red = 255;
                green = 0;
                blue = 0;
              }

              Color newColor = new Color(red, green, blue);
              colorImage.setRGB(x, y, newColor.getRGB());
          }
      }

      return colorImage;
  }

  public BufferedImage greenMonochrome(BufferedImage grayImage) {
      int width = grayImage.getWidth();
      int height = grayImage.getHeight();

      BufferedImage colorImage = new BufferedImage(width, height, BufferedImage.TYPE_INT_RGB);

      for (int y = 0; y < height; y++) {
          for (int x = 0; x < width; x++) {
              Color grayColor = new Color(grayImage.getRGB(x, y));
              int gray = grayColor.getGreen();

              int threshold = 200;
              int defaultValue = 255;
              int red = defaultValue;
              int green = defaultValue;
              int blue = defaultValue;
              
              if (gray < threshold) {
                red = 0;
                green = 255;
                blue = 0;
              }

              Color colorColor = new Color(red, green, blue);
              colorImage.setRGB(x, y, colorColor.getRGB());
          }
      }

      return colorImage;
  }

  public BufferedImage blueMonochrome(BufferedImage grayImage) {
      int width = grayImage.getWidth();
      int height = grayImage.getHeight();

      BufferedImage colorImage = new BufferedImage(width, height, BufferedImage.TYPE_INT_RGB);

      for (int y = 0; y < height; y++) {
          for (int x = 0; x < width; x++) {
              Color grayColor = new Color(grayImage.getRGB(x, y));
              int gray = grayColor.getBlue();

              int threshold = 200;
              int defaultValue = 255;
              int red = defaultValue;
              int green = defaultValue;
              int blue = defaultValue;
              
              if (gray < threshold) {
                red = 0;
                green = 0;
                blue = 255;
              }

              Color newColor = new Color(red, green, blue);
              colorImage.setRGB(x, y, newColor.getRGB());
          }
      }

      return colorImage;
  }

}