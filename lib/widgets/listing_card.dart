import 'package:flutter/material.dart';

import '../models/listing.dart';
import '../routes.dart';
import '../services/image_upload_service.dart';
import 'book_cover.dart';

class ListingCard extends StatelessWidget {
  const ListingCard({super.key, required this.listing});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final photo = listing.photoUrls.isEmpty
        ? null
        : ImageUploadService.resized(listing.photoUrls.first, width: 200, height: 280);

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () => Navigator.pushNamed(
          context,
          AppRoutes.listingDetail,
          arguments: listing.id,
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              BookCover(url: photo, width: 76, height: 104),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(listing.title,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: text.titleMedium),
                    Text(listing.author,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodyMedium),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(listing.priceText,
                            style: text.titleMedium?.copyWith(color: scheme.primary)),
                        if (!listing.isAvailable) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              ListingStatus.label(listing.status),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.labelMedium?.copyWith(color: scheme.error),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${ListingCondition.label(listing.condition)} • ${listing.area}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}