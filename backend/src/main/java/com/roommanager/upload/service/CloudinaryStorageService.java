package com.roommanager.upload.service;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.HexFormat;
import java.util.Map;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.web.multipart.MultipartFile;

import com.roommanager.common.error.ApiException;
import com.roommanager.upload.dto.UploadResponse;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * Permanent cloud image storage via Cloudinary (zero extra SDK dependencies).
 * Automatically activates when CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY, and CLOUDINARY_API_SECRET are set.
 */
public class CloudinaryStorageService implements StorageService {

    private static final long MAX_FILE_BYTES = 5L * 1024 * 1024;
    private static final Map<String, String> ALLOWED = Map.of(
            "image/jpeg", "jpg",
            "image/png", "png",
            "image/webp", "webp"
    );

    private final String cloudName;
    private final String apiKey;
    private final String apiSecret;
    private final String folder;
    private final ObjectMapper objectMapper;
    private final HttpClient httpClient = HttpClient.newHttpClient();

    public CloudinaryStorageService(
            String cloudName,
            String apiKey,
            String apiSecret,
            String folder,
            ObjectMapper objectMapper
    ) {
        this.cloudName = cloudName.trim();
        this.apiKey = apiKey.trim();
        this.apiSecret = apiSecret.trim();
        this.folder = folder.trim();
        this.objectMapper = objectMapper;
    }

    @Override
    public UploadResponse storeProofImage(MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Image file is required");
        }
        if (file.getSize() > MAX_FILE_BYTES) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Image file must be 5 MB or smaller");
        }
        String contentType = file.getContentType();
        String ext = contentType == null ? null : ALLOWED.get(contentType.toLowerCase());
        if (ext == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Only JPEG, PNG, and WebP images are allowed");
        }

        try {
            long timestamp = Instant.now().getEpochSecond();
            String publicId = UUID.randomUUID().toString();
            String toSign = "folder=" + folder + "&public_id=" + publicId + "&timestamp=" + timestamp + apiSecret;
            String signature = sha1Hex(toSign);

            String boundary = "----RoomLedgerBoundary" + UUID.randomUUID().toString().replace("-", "");
            byte[] body = buildMultipart(boundary, Map.of(
                    "api_key", apiKey,
                    "timestamp", String.valueOf(timestamp),
                    "folder", folder,
                    "public_id", publicId,
                    "signature", signature
            ), publicId + "." + ext, contentType, file.getBytes());

            HttpRequest req = HttpRequest.newBuilder()
                    .uri(URI.create("https://api.cloudinary.com/v1_1/" + cloudName + "/image/upload"))
                    .header("Content-Type", "multipart/form-data; boundary=" + boundary)
                    .POST(HttpRequest.BodyPublishers.ofByteArray(body))
                    .build();

            HttpResponse<String> resp = httpClient.send(req, HttpResponse.BodyHandlers.ofString());
            if (resp.statusCode() < 200 || resp.statusCode() >= 300) {
                throw new ApiException(HttpStatus.BAD_GATEWAY, "Failed to upload image to cloud storage");
            }
            JsonNode json = objectMapper.readTree(resp.body());
            String secureUrl = json.get("secure_url").asString();
            return new UploadResponse(publicId + "." + ext, secureUrl, contentType, file.getSize());
        } catch (ApiException ex) {
            throw ex;
        } catch (Exception ex) {
            throw new ApiException(HttpStatus.INTERNAL_SERVER_ERROR, "Cloud image upload failed");
        }
    }

    @Override
    public LoadedFile loadProofImage(String fileName) {
        throw new ApiException(HttpStatus.NOT_FOUND, "Cloud images are served directly via HTTPS URL");
    }

    private static String sha1Hex(String value) throws Exception {
        MessageDigest md = MessageDigest.getInstance("SHA-1");
        return HexFormat.of().formatHex(md.digest(value.getBytes(StandardCharsets.UTF_8)));
    }

    private static byte[] buildMultipart(
            String boundary,
            Map<String, String> fields,
            String filename,
            String contentType,
            byte[] fileBytes
    ) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        for (Map.Entry<String, String> entry : fields.entrySet()) {
            out.write(("--" + boundary + "\r\n").getBytes(StandardCharsets.UTF_8));
            out.write(("Content-Disposition: form-data; name=\"" + entry.getKey() + "\"\r\n\r\n").getBytes(StandardCharsets.UTF_8));
            out.write((entry.getValue() + "\r\n").getBytes(StandardCharsets.UTF_8));
        }
        out.write(("--" + boundary + "\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(("Content-Disposition: form-data; name=\"file\"; filename=\"" + filename + "\"\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(("Content-Type: " + contentType + "\r\n\r\n").getBytes(StandardCharsets.UTF_8));
        out.write(fileBytes);
        out.write(("\r\n--" + boundary + "--\r\n").getBytes(StandardCharsets.UTF_8));
        return out.toByteArray();
    }
}
